import AppKit
import Combine
import Foundation
import ServiceManagement
import SwiftUI
import VimKeyCore

public enum ThemePreference: String, CaseIterable, Sendable, Identifiable {
    case system
    case dark
    case light

    public var id: String { rawValue }

    public var chineseLabel: String {
        switch self {
        case .system: return "跟随系统"
        case .dark: return "深色"
        case .light: return "浅色"
        }
    }

    public var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .dark: return .dark
        case .light: return .light
        }
    }
}

private enum ManualNotchOverride {
    case none
    case forceExpanded
    case forceCollapsed
}

/// High-frequency transient UI interaction state isolated from `AppController`
/// so keystroke flashes and pointer hovers never re-render the main shell or hint inspector.
@MainActor
public final class KeyboardInteractionState: ObservableObject {
    @Published public var activePressedKey: PhysicalKeyID? = nil
    @Published public var hoveredHintKeys: Set<PhysicalKeyID> = []
    @Published public var hoveredKeyboardKey: PhysicalKeyID? = nil

    private var keyFlashWorkItem: DispatchWorkItem?

    public init() {}

    public func flashKey(_ key: PhysicalKeyID) {
        if activePressedKey != key {
            activePressedKey = key
        }
        keyFlashWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                self?.activePressedKey = nil
            }
        }
        keyFlashWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22, execute: work)
    }

    public func clearHover() {
        if !hoveredHintKeys.isEmpty { hoveredHintKeys = [] }
        if hoveredKeyboardKey != nil { hoveredKeyboardKey = nil }
    }
}

@MainActor
public final class AppController: ObservableObject {
    public let interaction = KeyboardInteractionState()

    @Published public private(set) var snapshot: GrammarSnapshot
    @Published public private(set) var displayTopology: DisplayTopology
    @Published public private(set) var monitorStatus: GlobalMonitorStatus = .needsAccessibilityPermission
    @Published public private(set) var isWindowVisible: Bool = false
    @Published public private(set) var isCollapsedInNotch: Bool = false
    @Published public private(set) var notchMetrics: NotchMetrics = .fallback
    @Published public private(set) var topSafeInset: CGFloat = 38
    @Published public private(set) var frontmostAppName: String = ""
    @Published public private(set) var frontmostBundleID: String = ""
    @Published public private(set) var launchAtLogin: Bool = false

    @Published public var displayStyle: CompanionDisplayStyle {
        didSet {
            UserDefaults.standard.set(displayStyle.rawValue, forKey: DefaultsKey.displayStyle)
            if displayStyle == .notchIsland {
                if !autoRetractToNotch {
                    autoRetractToNotch = true
                }
                if !onlyMonitorEditors {
                    onlyMonitorEditors = true
                }
            }
            manualNotchOverride = .none
            syncWindowState(animated: true)
        }
    }

    @Published public var themePreference: ThemePreference {
        didSet {
            UserDefaults.standard.set(themePreference.rawValue, forKey: DefaultsKey.themePreference)
        }
    }

    @Published public var onlyMonitorEditors: Bool {
        didSet {
            UserDefaults.standard.set(onlyMonitorEditors, forKey: DefaultsKey.onlyMonitorEditors)
            manualNotchOverride = .none
            syncWindowState(animated: true)
        }
    }

    @Published public var autoRetractToNotch: Bool {
        didSet {
            UserDefaults.standard.set(autoRetractToNotch, forKey: DefaultsKey.autoRetractToNotch)
            manualNotchOverride = .none
            syncWindowState(animated: true)
        }
    }

    @Published public var floatingAlwaysOnTop: Bool {
        didSet {
            UserDefaults.standard.set(floatingAlwaysOnTop, forKey: DefaultsKey.floatingAlwaysOnTop)
            syncWindowState(animated: false)
        }
    }

    @Published public var recognizeInsertJKJJ: Bool {
        didSet {
            UserDefaults.standard.set(recognizeInsertJKJJ, forKey: DefaultsKey.recognizeInsertJKJJ)
            engine.recognizeInsertJKJJ = recognizeInsertJKJJ
        }
    }

    @Published public var enableGlobalNotchHotkey: Bool {
        didSet {
            UserDefaults.standard.set(enableGlobalNotchHotkey, forKey: DefaultsKey.enableGlobalNotchHotkey)
        }
    }

    @Published public var customAllowedBundleIDs: Set<String> {
        didSet {
            UserDefaults.standard.set(Array(customAllowedBundleIDs), forKey: DefaultsKey.customAllowedBundleIDs)
            syncWindowState(animated: true)
        }
    }

    @Published public var customAllowedAppNames: [String: String] {
        didSet {
            UserDefaults.standard.set(customAllowedAppNames, forKey: DefaultsKey.customAllowedAppNames)
        }
    }

    @Published public var singleScreenPreviewEnabled: Bool = false {
        didSet {
            syncWindowState(animated: true)
        }
    }

    @Published public var localPracticeInputEnabled: Bool = false {
        didSet {
            keyMonitor.setLocalPracticeMonitorEnabled(localPracticeInputEnabled)
            if localPracticeInputEnabled && isCollapsedInNotch {
                manualNotchOverride = .forceExpanded
                syncWindowState(animated: true)
            } else {
                windowManager.updateKeyboardFocus(localPracticeInputEnabled && !isCollapsedInNotch)
            }
        }
    }

    @Published public var showSettingsPopover: Bool = false

    private var temporarilyHiddenOnExternal: Bool = false
    private var manualNotchOverride: ManualNotchOverride = .none
    private var lastExternalBundleID: String = ""
    private var engine = VimGrammarEngine()
    private let displayMonitor = DisplayMonitor()
    private let keyMonitor = GlobalKeyMonitor()
    private let windowManager = WindowManager()
    private var menuBarController: MenuBarController?

    private enum DefaultsKey {
        static let displayStyle = "VimKey.displayStyle"
        static let themePreference = "VimKey.themePreference"
        static let onlyMonitorEditors = "VimKey.onlyMonitorEditors"
        static let autoRetractToNotch = "VimKey.autoRetractToNotch"
        static let floatingAlwaysOnTop = "VimKey.floatingAlwaysOnTop"
        static let recognizeInsertJKJJ = "VimKey.recognizeInsertJKJJ"
        static let enableGlobalNotchHotkey = "VimKey.enableGlobalNotchHotkey"
        static let customAllowedBundleIDs = "VimKey.customAllowedBundleIDs"
        static let customAllowedAppNames = "VimKey.customAllowedAppNames"
    }

    public static let defaultEditorBundleIDs: Set<String> = [
        "com.apple.Terminal",
        "com.googlecode.iterm2",
        "com.mitchellh.ghostty",
        "com.github.wez.wezterm",
        "net.kovidgoyal.kitty",
        "org.alacritty",
        "io.alacritty",
        "dev.warp.Warp-Stable",
        "com.raphaelamorim.rio",
        "org.tabby",
        "co.zeit.hyper",
        "com.microsoft.VSCode",
        "com.microsoft.VSCodeInsiders",
        "com.vscodium",
        "com.todesktop.230313mzl4w4u92", // Cursor
        "com.exafunction.windsurf",
        "dev.zed.Zed",
        "com.apple.dt.Xcode",
        "org.vim.MacVim",
        "com.neovide.neovide",
        "com.qvacua.VimR",
        "com.sublimetext.4",
        "com.sublimetext.3",
        "com.panic.Nova",
        "md.obsidian"
    ]

    private static let editorBundlePrefixes: [String] = [
        "com.jetbrains.",
        "com.microsoft.VSCode",
        "dev.zed.",
        "com.google.antigravity"
    ]

    private static let editorNameKeywords: [String] = [
        "terminal", "iterm", "ghostty", "wezterm", "kitty", "alacritty", "warp", "tabby",
        "visual studio code", "code", "cursor", "windsurf", "zed", "antigravity",
        "xcode", "vim", "nvim", "neovide", "sublime", "obsidian", "emacs", "trae", "kiro",
        "intellij", "pycharm", "webstorm", "goland", "clion", "rider", "datagrip", "android studio"
    ]

    public init() {
        let defaults = UserDefaults.standard
        let savedStyle = defaults.string(forKey: DefaultsKey.displayStyle)
            .flatMap(CompanionDisplayStyle.init(rawValue:)) ?? .notchIsland
        let savedTheme = defaults.string(forKey: DefaultsKey.themePreference)
            .flatMap(ThemePreference.init(rawValue:)) ?? .system
        let savedFilter = defaults.object(forKey: DefaultsKey.onlyMonitorEditors) != nil
            ? defaults.bool(forKey: DefaultsKey.onlyMonitorEditors)
            : false
        let savedAutoRetract = defaults.object(forKey: DefaultsKey.autoRetractToNotch) != nil
            ? defaults.bool(forKey: DefaultsKey.autoRetractToNotch)
            : true
        let savedAlwaysOnTop = defaults.object(forKey: DefaultsKey.floatingAlwaysOnTop) != nil
            ? defaults.bool(forKey: DefaultsKey.floatingAlwaysOnTop)
            : true
        let savedJKJJ = defaults.object(forKey: DefaultsKey.recognizeInsertJKJJ) != nil
            ? defaults.bool(forKey: DefaultsKey.recognizeInsertJKJJ)
            : true
        let savedHotkey = defaults.object(forKey: DefaultsKey.enableGlobalNotchHotkey) != nil
            ? defaults.bool(forKey: DefaultsKey.enableGlobalNotchHotkey)
            : true
        let savedCustom = Set(defaults.stringArray(forKey: DefaultsKey.customAllowedBundleIDs) ?? [])
        let savedNames = defaults.dictionary(forKey: DefaultsKey.customAllowedAppNames) as? [String: String] ?? [:]

        self.displayStyle = savedStyle
        self.themePreference = savedTheme
        self.onlyMonitorEditors = savedFilter
        self.autoRetractToNotch = savedAutoRetract
        self.floatingAlwaysOnTop = savedAlwaysOnTop
        self.recognizeInsertJKJJ = savedJKJJ
        self.enableGlobalNotchHotkey = savedHotkey
        self.customAllowedBundleIDs = savedCustom
        self.customAllowedAppNames = savedNames
        self.displayTopology = displayMonitor.topology
        self.launchAtLogin = (SMAppService.mainApp.status == .enabled)

        engine.recognizeInsertJKJJ = savedJKJJ
        self.snapshot = engine.makeSnapshot()

        wireCallbacks()
    }

    public func start<Content: View>(rootView: Content, forcePreviewOnLaunch: Bool) {
        windowManager.ensurePanel(rootView: rootView)
        menuBarController = MenuBarController(controller: self)

        if forcePreviewOnLaunch && !displayTopology.shouldAutoShowOnBuiltIn {
            singleScreenPreviewEnabled = true
            if !AXIsProcessTrusted() {
                localPracticeInputEnabled = true
            }
        }

        keyMonitor.start()
        monitorStatus = keyMonitor.status
        frontmostAppName = keyMonitor.frontmostAppName
        frontmostBundleID = keyMonitor.frontmostBundleID
        lastExternalBundleID = frontmostBundleID

        syncWindowState(animated: false)
        refreshMenuBar()
    }

    public func stop() {
        keyMonitor.stop()
    }

    public var isGlobalMonitorActive: Bool {
        if case .active = monitorStatus { return true }
        return false
    }

    public var isFrontmostAppAnEditor: Bool {
        isEditorApp(name: frontmostAppName, bundleID: frontmostBundleID)
    }

    public var isMonitoringCurrentApp: Bool {
        if localPracticeInputEnabled { return true }
        if !onlyMonitorEditors { return true }
        if frontmostBundleID == Bundle.main.bundleIdentifier { return true }
        return isFrontmostAppAnEditor
    }

    private func isEditorApp(name: String, bundleID: String) -> Bool {
        if bundleID.isEmpty && name.isEmpty { return true }
        if bundleID == Bundle.main.bundleIdentifier { return true }
        if Self.defaultEditorBundleIDs.contains(bundleID) || customAllowedBundleIDs.contains(bundleID) {
            return true
        }
        for prefix in Self.editorBundlePrefixes where bundleID.hasPrefix(prefix) {
            return true
        }
        let lowerName = name.lowercased()
        let lowerBundle = bundleID.lowercased()
        for kw in Self.editorNameKeywords {
            if lowerName == kw || lowerName.contains(kw) || lowerBundle.contains(kw) {
                if lowerBundle.contains("safari") || lowerBundle.contains("chrome") || lowerBundle.contains("firefox") || lowerBundle.contains("arc") || lowerBundle.contains("wechat") || lowerBundle.contains("finder") {
                    return false
                }
                return true
            }
        }
        return false
    }

    private var shouldCollapseIntoNotch: Bool {
        if localPracticeInputEnabled { return false }
        if showSettingsPopover { return false }

        switch manualNotchOverride {
        case .forceCollapsed:
            return true
        case .forceExpanded:
            return false
        case .none:
            break
        }

        let autoNotchEnabled = autoRetractToNotch || displayStyle == .notchIsland
        if onlyMonitorEditors && autoNotchEnabled {
            return !isFrontmostAppAnEditor
        }
        return false
    }

    // MARK: - User Actions

    public func setDisplayStyle(_ style: CompanionDisplayStyle) {
        displayStyle = style
    }

    public func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            launchAtLogin = (SMAppService.mainApp.status == .enabled)
        } catch {
            launchAtLogin = (SMAppService.mainApp.status == .enabled)
            fputs("[VimKey] Launch at login toggle failed: \(error.localizedDescription)\n", stderr)
        }
    }

    public func collapseToNotch() {
        localPracticeInputEnabled = false
        showSettingsPopover = false
        interaction.clearHover()
        manualNotchOverride = .forceCollapsed
        syncWindowState(animated: true)
    }

    public func expandFromNotch() {
        manualNotchOverride = .forceExpanded
        syncWindowState(animated: true)
    }

    public func toggleNotchCollapse() {
        if !isWindowVisible {
            handleAppReopen()
            return
        }
        if isCollapsedInNotch {
            expandFromNotch()
        } else {
            collapseToNotch()
        }
    }

    public func toggleSingleScreenPreview() {
        singleScreenPreviewEnabled.toggle()
        if singleScreenPreviewEnabled && !isGlobalMonitorActive {
            localPracticeInputEnabled = true
        } else if !singleScreenPreviewEnabled {
            localPracticeInputEnabled = false
        }
    }

    public func toggleExternalDisplayVisibility() {
        temporarilyHiddenOnExternal.toggle()
        syncWindowState(animated: true)
    }

    public func handleAppReopen() {
        manualNotchOverride = .forceExpanded
        if displayTopology.shouldAutoShowOnBuiltIn {
            temporarilyHiddenOnExternal = false
            syncWindowState(animated: true)
        } else {
            if !singleScreenPreviewEnabled {
                singleScreenPreviewEnabled = true
                if !isGlobalMonitorActive {
                    localPracticeInputEnabled = true
                }
            } else {
                syncWindowState(animated: true)
            }
        }
    }

    public func hideCurrentWindow() {
        interaction.clearHover()
        if displayTopology.shouldAutoShowOnBuiltIn {
            temporarilyHiddenOnExternal = true
        } else {
            singleScreenPreviewEnabled = false
            localPracticeInputEnabled = false
        }
        syncWindowState(animated: true)
    }

    public func toggleLocalPracticeInput() {
        localPracticeInputEnabled.toggle()
    }

    public func requestAccessibilityPermission() {
        keyMonitor.requestAccessibilityPermission()
    }

    public func openInputMonitoringSettings() {
        keyMonitor.openInputMonitoringSettings()
    }

    public func recheckPermissionNow() {
        keyMonitor.recheckPermissionNow()
    }

    public func allowCurrentFrontmostApp() {
        guard !frontmostBundleID.isEmpty else { return }
        customAllowedAppNames[frontmostBundleID] = frontmostAppName.isEmpty ? frontmostBundleID : frontmostAppName
        customAllowedBundleIDs.insert(frontmostBundleID)
    }

    public func removeCustomAllowedApp(_ bundleID: String) {
        customAllowedBundleIDs.remove(bundleID)
        customAllowedAppNames.removeValue(forKey: bundleID)
    }

    public func setVimMode(_ mode: VimMode) {
        engine.setMode(mode)
        publishSnapshot()
    }

    public func resetToNormal() {
        engine.resetToNormal()
        publishSnapshot()
    }

    public func clearHistory() {
        engine.clearHistory()
        publishSnapshot()
    }

    public func simulateKey(_ token: KeyToken) {
        if let phys = token.physicalKey {
            interaction.flashKey(phys)
        }
        if engine.process(token) {
            publishSnapshot()
        }
    }

    public func simulateSequence(_ tokens: [KeyToken]) {
        var didChange = false
        for token in tokens {
            if engine.process(token) {
                didChange = true
            }
            if let phys = token.physicalKey {
                interaction.flashKey(phys)
            }
        }
        if didChange {
            publishSnapshot()
        }
    }

    /// Used strictly by offline snapshot rendering scripts for clean README hero visuals.
    public func configurePreviewPresentation(activeAppName: String) {
        monitorStatus = .active(backend: "Preview")
        frontmostAppName = activeAppName
    }

    // MARK: - Internal Wiring

    private func wireCallbacks() {
        displayMonitor.onTopologyChange = { [weak self] topology in
            guard let self else { return }
            self.displayTopology = topology
            if topology.shouldAutoShowOnBuiltIn {
                self.temporarilyHiddenOnExternal = false
                self.singleScreenPreviewEnabled = false
            }
            self.syncWindowState(animated: true)
            self.refreshMenuBar()
        }

        keyMonitor.onStatusChange = { [weak self] status in
            guard let self else { return }
            self.monitorStatus = status
            if case .active = status, self.displayTopology.shouldAutoShowOnBuiltIn, self.localPracticeInputEnabled {
                self.localPracticeInputEnabled = false
            }
            self.refreshMenuBar()
        }

        keyMonitor.onFrontmostAppChange = { [weak self] name, bundleID in
            guard let self else { return }
            self.frontmostAppName = name
            self.frontmostBundleID = bundleID

            if bundleID != Bundle.main.bundleIdentifier && bundleID != self.lastExternalBundleID {
                self.lastExternalBundleID = bundleID
                self.manualNotchOverride = .none
                // Clear any half-typed partial sequence when switching apps to avoid cross-app state bleed
                if !self.engine.sequenceTokens.isEmpty {
                    self.engine.clearPendingSequence()
                    self.publishSnapshot()
                }
                if self.isWindowVisible {
                    self.syncWindowState(animated: true)
                }
            }
        }

        keyMonitor.onKeyEvent = { [weak self] event in
            self?.handleCapturedEvent(event)
        }
    }

    private func handleCapturedEvent(_ event: CapturedKeyEvent) {
        if event.isGlobalToggleHotkey && enableGlobalNotchHotkey {
            toggleNotchCollapse()
            return
        }

        guard isMonitoringCurrentApp else { return }

        if event.isFlagChangeOnly {
            let changed = engine.setHeldModifiers(event.modifiers)
            if changed && isWindowVisible && !isCollapsedInNotch {
                publishSnapshot()
            }
            return
        }

        let modChanged = engine.setHeldModifiers(event.modifiers)

        // Avoid waking SwiftUI animations when hidden or tucked into the notch
        if isWindowVisible && !isCollapsedInNotch, let phys = event.physicalKey {
            interaction.flashKey(phys)
        }

        var grammarChanged = modChanged
        if let token = event.token {
            if engine.process(token) {
                grammarChanged = true
            }
        }

        if grammarChanged {
            publishSnapshot()
        }
    }

    private func publishSnapshot() {
        let updated = engine.makeSnapshot()
        if updated != snapshot {
            snapshot = updated
            refreshMenuBar()
        }
    }

    private func syncWindowState(animated: Bool) {
        let collapsed = shouldCollapseIntoNotch

        if displayTopology.shouldAutoShowOnBuiltIn && !temporarilyHiddenOnExternal {
            if let builtIn = displayMonitor.builtInScreen() {
                present(on: builtIn, collapsed: collapsed, animated: animated)
                return
            }
        }

        if singleScreenPreviewEnabled, let fallback = displayMonitor.previewFallbackScreen() {
            present(on: fallback, collapsed: collapsed, animated: animated)
            return
        }

        windowManager.hide(animated: animated)
        isWindowVisible = false
        isCollapsedInNotch = false
        refreshMenuBar()
    }

    private func present(on screen: NSScreen, collapsed: Bool, animated: Bool) {
        let metrics = windowManager.computeNotchMetrics(for: screen)
        if notchMetrics != metrics { notchMetrics = metrics }
        let safeTop = windowManager.computeTopSafeInset(for: screen, style: displayStyle)
        if topSafeInset != safeTop { topSafeInset = safeTop }
        if isCollapsedInNotch != collapsed { isCollapsedInNotch = collapsed }

        windowManager.show(
            on: screen,
            style: displayStyle,
            isCollapsedInNotch: collapsed,
            alwaysOnTop: floatingAlwaysOnTop,
            acceptsKeyboardFocus: localPracticeInputEnabled,
            animated: animated
        )
        if !isWindowVisible { isWindowVisible = true }
        refreshMenuBar()
    }

    private func refreshMenuBar() {
        menuBarController?.updateBadge(
            mode: snapshot.mode,
            isVisible: isWindowVisible,
            hasExternal: displayTopology.hasExternalDisplay
        )
    }
}
