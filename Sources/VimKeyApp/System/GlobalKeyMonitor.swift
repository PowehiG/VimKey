import AppKit
import ApplicationServices
import Carbon
import Foundation
import VimKeyCore

public struct CapturedKeyEvent: Sendable {
    public let token: KeyToken?
    public let physicalKey: PhysicalKeyID?
    public let modifiers: ModifierSet
    public let isFlagChangeOnly: Bool
    public let isGlobalToggleHotkey: Bool

    public init(
        token: KeyToken?,
        physicalKey: PhysicalKeyID?,
        modifiers: ModifierSet,
        isFlagChangeOnly: Bool,
        isGlobalToggleHotkey: Bool = false
    ) {
        self.token = token
        self.physicalKey = physicalKey
        self.modifiers = modifiers
        self.isFlagChangeOnly = isFlagChangeOnly
        self.isGlobalToggleHotkey = isGlobalToggleHotkey
    }
}

public enum GlobalMonitorStatus: Equatable, Sendable {
    case active(backend: String)
    case needsAccessibilityPermission
    case needsInputMonitoringOrReadd
}

@MainActor
public final class GlobalKeyMonitor {
    public private(set) var status: GlobalMonitorStatus = .needsAccessibilityPermission
    public private(set) var frontmostAppName: String = ""
    public private(set) var frontmostBundleID: String = ""

    public var onKeyEvent: ((CapturedKeyEvent) -> Void)?
    public var onStatusChange: ((GlobalMonitorStatus) -> Void)?
    public var onFrontmostAppChange: ((String, String) -> Void)?

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var globalNSEventMonitor: Any?
    private var permissionPollTimer: Timer?
    private var workspaceObserver: NSObjectProtocol?
    private var appActiveObserver: NSObjectProtocol?
    private var localKeyMonitor: Any?
    private var localFlagsMonitor: Any?

    public init() {
        updateFrontmostApp()
        workspaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.updateFrontmostApp()
                self?.recheckPermissionAndAttachIfNeeded()
            }
        }
        appActiveObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.recheckPermissionAndAttachIfNeeded()
            }
        }
    }

    public func start() {
        refreshPermissionAndInstall(promptIfUntrusted: false)
        startPermissionPollingIfNeeded()
    }

    public func stop() {
        stopGlobalMonitors()
        stopLocalPracticeMonitor()
        permissionPollTimer?.invalidate()
        permissionPollTimer = nil
        if let workspaceObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(workspaceObserver)
            self.workspaceObserver = nil
        }
        if let appActiveObserver {
            NotificationCenter.default.removeObserver(appActiveObserver)
            self.appActiveObserver = nil
        }
    }

    public func recheckPermissionNow() {
        stopGlobalMonitors()
        refreshPermissionAndInstall(promptIfUntrusted: false)
        startPermissionPollingIfNeeded()
    }

    public func requestAccessibilityPermission() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)

        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
        startPermissionPollingIfNeeded()
    }

    public func openInputMonitoringSettings() {
        _ = CGRequestListenEventAccess()
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
            NSWorkspace.shared.open(url)
        }
        startPermissionPollingIfNeeded()
    }

    public func setLocalPracticeMonitorEnabled(_ enabled: Bool) {
        if enabled {
            startLocalPracticeMonitor()
        } else {
            stopLocalPracticeMonitor()
        }
    }

    private func updateFrontmostApp() {
        if let app = NSWorkspace.shared.frontmostApplication {
            frontmostAppName = app.localizedName ?? "Unknown"
            frontmostBundleID = app.bundleIdentifier ?? ""
            onFrontmostAppChange?(frontmostAppName, frontmostBundleID)
        }
    }

    private func recheckPermissionAndAttachIfNeeded() {
        if case .active = status {
            // Re-ensure tap stays enabled if macOS ever paused it
            if let tap = eventTap, !CGEvent.tapIsEnabled(tap: tap) {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return
        }
        refreshPermissionAndInstall(promptIfUntrusted: false)
    }

    private func refreshPermissionAndInstall(promptIfUntrusted: Bool) {
        updateFrontmostApp()
        let axTrusted: Bool
        if promptIfUntrusted {
            let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
            axTrusted = AXIsProcessTrustedWithOptions(options)
        } else {
            axTrusted = AXIsProcessTrusted()
        }

        let listenTrusted = CGPreflightListenEventAccess()
        if axTrusted || listenTrusted {
            if installGlobalMonitor(preferDefaultTap: axTrusted) {
                return
            }
            updateStatus(.needsInputMonitoringOrReadd)
        } else {
            if status != .needsAccessibilityPermission {
                fputs("[VimKey] Permission check | AXIsProcessTrusted=\(axTrusted) | ListenEventAccess=\(listenTrusted)\n", stderr)
            }
            stopGlobalMonitors()
            updateStatus(.needsAccessibilityPermission)
        }
    }

    private func startPermissionPollingIfNeeded() {
        guard permissionPollTimer == nil else { return }
        permissionPollTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if case .active = self.status {
                    self.permissionPollTimer?.invalidate()
                    self.permissionPollTimer = nil
                    return
                }
                self.refreshPermissionAndInstall(promptIfUntrusted: false)
                if case .active = self.status {
                    self.permissionPollTimer?.invalidate()
                    self.permissionPollTimer = nil
                }
            }
        }
    }

    @discardableResult
    private func installGlobalMonitor(preferDefaultTap: Bool) -> Bool {
        stopGlobalMonitors()

        // 1. Primary: CGEventTap with .defaultTap (works with Accessibility permission alone!
        //    We always return the event untouched so there is zero interference or lag.)
        //    Secondary: .listenOnly (works when Input Monitoring is granted).
        let optionOrder: [(CGEventTapOptions, String)] = preferDefaultTap
            ? [(.defaultTap, "CGEventTap"), (.listenOnly, "CGEventTap(listenOnly)")]
            : [(.listenOnly, "CGEventTap(listenOnly)"), (.defaultTap, "CGEventTap")]

        for (tapOption, label) in optionOrder {
            if createEventTap(options: tapOption, label: label) {
                fputs("[VimKey] Global monitor active via \(label)\n", stderr)
                updateStatus(.active(backend: label))
                return true
            }
        }

        // 2. Fallback: NSEvent global monitor (works with Accessibility permission on macOS)
        let monitor = NSEvent.addGlobalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            let captured: CapturedKeyEvent?
            if event.type == .flagsChanged {
                let mods = GlobalKeyMonitor.modifierSet(from: event.modifierFlags)
                let phys = PhysicalKeyID.from(keyCode: event.keyCode)
                captured = CapturedKeyEvent(token: nil, physicalKey: phys, modifiers: mods, isFlagChangeOnly: true)
            } else {
                captured = GlobalKeyMonitor.translate(nsEvent: event)
            }
            if let captured {
                Task { @MainActor [weak self] in
                    self?.onKeyEvent?(captured)
                }
            }
        }

        if let monitor {
            globalNSEventMonitor = monitor
            fputs("[VimKey] Global monitor active via NSEventGlobalMonitor\n", stderr)
            updateStatus(.active(backend: "NSEvent"))
            return true
        }

        fputs("[VimKey] Failed to create CGEventTap and NSEvent global monitor\n", stderr)
        return false
    }

    private func createEventTap(options: CGEventTapOptions, label: String) -> Bool {
        let mask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.flagsChanged.rawValue)
        let refcon = Unmanaged.passUnretained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: options,
            eventsOfInterest: CGEventMask(mask),
            callback: { _, type, event, userInfo in
                guard let userInfo else { return Unmanaged.passUnretained(event) }
                let monitor = Unmanaged<GlobalKeyMonitor>.fromOpaque(userInfo).takeUnretainedValue()

                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    Task { @MainActor in
                        if let activeTap = monitor.eventTap {
                            CGEvent.tapEnable(tap: activeTap, enable: true)
                        }
                    }
                    return Unmanaged.passUnretained(event)
                }

                if let captured = GlobalKeyMonitor.translate(cgEvent: event, type: type) {
                    Task { @MainActor in
                        monitor.onKeyEvent?(captured)
                    }
                }
                return Unmanaged.passUnretained(event)
            },
            userInfo: refcon
        ) else {
            return false
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        eventTap = tap
        runLoopSource = source
        return true
    }

    private func stopGlobalMonitors() {
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
            runLoopSource = nil
        }
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
            eventTap = nil
        }
        if let globalNSEventMonitor {
            NSEvent.removeMonitor(globalNSEventMonitor)
            self.globalNSEventMonitor = nil
        }
    }

    private func updateStatus(_ newStatus: GlobalMonitorStatus) {
        if status != newStatus {
            status = newStatus
            onStatusChange?(newStatus)
        }
    }

    // MARK: - Local Practice Monitor (works even without Accessibility permission)

    private func startLocalPracticeMonitor() {
        guard localKeyMonitor == nil else { return }

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.modifierFlags.contains(.command) {
                return event
            }
            if let captured = GlobalKeyMonitor.translate(nsEvent: event) {
                Task { @MainActor [weak self] in
                    self?.onKeyEvent?(captured)
                }
                return nil
            }
            return event
        }

        localFlagsMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            let mods = GlobalKeyMonitor.modifierSet(from: event.modifierFlags)
            let phys = PhysicalKeyID.from(keyCode: event.keyCode)
            let captured = CapturedKeyEvent(token: nil, physicalKey: phys, modifiers: mods, isFlagChangeOnly: true)
            Task { @MainActor [weak self] in
                self?.onKeyEvent?(captured)
            }
            return event
        }
    }

    private func stopLocalPracticeMonitor() {
        if let localKeyMonitor {
            NSEvent.removeMonitor(localKeyMonitor)
            self.localKeyMonitor = nil
        }
        if let localFlagsMonitor {
            NSEvent.removeMonitor(localFlagsMonitor)
            self.localFlagsMonitor = nil
        }
    }

    // MARK: - Event Translation

    private static func translate(cgEvent: CGEvent, type: CGEventType) -> CapturedKeyEvent? {
        let keyCode = UInt16(cgEvent.getIntegerValueField(.keyboardEventKeycode))
        let flags = cgEvent.flags
        let mods = modifierSet(from: flags)
        let phys = PhysicalKeyID.from(keyCode: keyCode)

        if type == .flagsChanged {
            return CapturedKeyEvent(token: nil, physicalKey: phys, modifiers: mods, isFlagChangeOnly: true)
        }

        guard type == .keyDown else { return nil }

        // Global shortcut: Control + Option + V toggles Notch Island / Preview
        if keyCode == UInt16(kVK_ANSI_V),
           mods.contains(.control),
           mods.contains(.option),
           !mods.contains(.command) {
            return CapturedKeyEvent(token: nil, physicalKey: phys, modifiers: mods, isFlagChangeOnly: false, isGlobalToggleHotkey: true)
        }

        if mods.contains(.command) {
            return CapturedKeyEvent(token: nil, physicalKey: phys, modifiers: mods, isFlagChangeOnly: false)
        }

        let unicode = extractUnicodeString(from: cgEvent)
        let token = buildToken(keyCode: keyCode, physicalKey: phys, unicode: unicode, modifiers: mods)
        return CapturedKeyEvent(token: token, physicalKey: phys, modifiers: mods, isFlagChangeOnly: false)
    }

    private static func translate(nsEvent: NSEvent) -> CapturedKeyEvent? {
        let keyCode = nsEvent.keyCode
        let mods = modifierSet(from: nsEvent.modifierFlags)
        let phys = PhysicalKeyID.from(keyCode: keyCode)

        if keyCode == UInt16(kVK_ANSI_V),
           mods.contains(.control),
           mods.contains(.option),
           !mods.contains(.command) {
            return CapturedKeyEvent(token: nil, physicalKey: phys, modifiers: mods, isFlagChangeOnly: false, isGlobalToggleHotkey: true)
        }

        if mods.contains(.command) {
            return CapturedKeyEvent(token: nil, physicalKey: phys, modifiers: mods, isFlagChangeOnly: false)
        }
        let unicode = nsEvent.characters ?? ""
        let token = buildToken(keyCode: keyCode, physicalKey: phys, unicode: unicode, modifiers: mods)
        return CapturedKeyEvent(token: token, physicalKey: phys, modifiers: mods, isFlagChangeOnly: false)
    }

    private static func buildToken(
        keyCode: UInt16,
        physicalKey: PhysicalKeyID?,
        unicode: String,
        modifiers: ModifierSet
    ) -> KeyToken? {
        switch Int(keyCode) {
        case kVK_Escape: return .escape
        case kVK_Return, kVK_ANSI_KeypadEnter: return .enter
        case kVK_Delete: return .backspace
        case kVK_ForwardDelete: return .forwardDelete
        case kVK_Tab: return .tab
        case kVK_LeftArrow: return .left
        case kVK_RightArrow: return .right
        case kVK_DownArrow: return .down
        case kVK_UpArrow: return .up
        case kVK_Space: return .space
        default: break
        }

        if modifiers.contains(.control) {
            if let phys = physicalKey {
                if let letter = phys.baseLetter {
                    return .ctrl(letter)
                }
                if phys == .leftBracket {
                    return .ctrl("[")
                }
            }
            return nil
        }

        if modifiers.contains(.option) {
            return nil
        }

        if let ch = unicode.first, ch.isASCII, let scalar = ch.unicodeScalars.first, scalar.value >= 0x21 && scalar.value <= 0x7E {
            return .char(ch)
        }

        // Hardware keyCode fallback (ensures Vim keys still register even when a CJK IME is active!)
        if let phys = physicalKey {
            return fallbackToken(for: phys, shifted: modifiers.contains(.shift))
        }

        return nil
    }

    private static func fallbackToken(for key: PhysicalKeyID, shifted: Bool) -> KeyToken? {
        if let letter = key.baseLetter {
            return .char(shifted ? Character(String(letter).uppercased()) : letter)
        }
        switch key {
        case .grave: return .char(shifted ? "~" : "`")
        case .digit1: return .char(shifted ? "!" : "1")
        case .digit2: return .char(shifted ? "@" : "2")
        case .digit3: return .char(shifted ? "#" : "3")
        case .digit4: return .char(shifted ? "$" : "4")
        case .digit5: return .char(shifted ? "%" : "5")
        case .digit6: return .char(shifted ? "^" : "6")
        case .digit7: return .char(shifted ? "&" : "7")
        case .digit8: return .char(shifted ? "*" : "8")
        case .digit9: return .char(shifted ? "(" : "9")
        case .digit0: return .char(shifted ? ")" : "0")
        case .minus: return .char(shifted ? "_" : "-")
        case .equal: return .char(shifted ? "+" : "=")
        case .leftBracket: return .char(shifted ? "{" : "[")
        case .rightBracket: return .char(shifted ? "}" : "]")
        case .backslash: return .char(shifted ? "|" : "\\")
        case .semicolon: return .char(shifted ? ":" : ";")
        case .quote: return .char(shifted ? "\"" : "'")
        case .comma: return .char(shifted ? "<" : ",")
        case .period: return .char(shifted ? ">" : ".")
        case .slash: return .char(shifted ? "?" : "/")
        default: return nil
        }
    }

    private static func extractUnicodeString(from event: CGEvent) -> String {
        var length = 0
        var chars = [UniChar](repeating: 0, count: 8)
        event.keyboardGetUnicodeString(maxStringLength: 8, actualStringLength: &length, unicodeString: &chars)
        guard length > 0 else { return "" }
        return String(utf16CodeUnits: Array(chars.prefix(length)), count: length)
    }

    private static func modifierSet(from flags: CGEventFlags) -> ModifierSet {
        var set: ModifierSet = []
        if flags.contains(.maskShift) { set.insert(.shift) }
        if flags.contains(.maskControl) { set.insert(.control) }
        if flags.contains(.maskAlternate) { set.insert(.option) }
        if flags.contains(.maskCommand) { set.insert(.command) }
        return set
    }

    private static func modifierSet(from flags: NSEvent.ModifierFlags) -> ModifierSet {
        var set: ModifierSet = []
        if flags.contains(.shift) { set.insert(.shift) }
        if flags.contains(.control) { set.insert(.control) }
        if flags.contains(.option) { set.insert(.option) }
        if flags.contains(.command) { set.insert(.command) }
        return set
    }
}
