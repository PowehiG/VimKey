import AppKit
import Foundation
import VimKeyCore

@MainActor
public final class MenuBarController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private weak var controller: AppController?

    public init(controller: AppController) {
        self.controller = controller
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        configureButton()
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    public func updateBadge(mode: VimMode, isVisible: Bool, hasExternal: Bool) {
        guard let button = statusItem.button else { return }
        let symbolName = isVisible ? "keyboard.fill" : "keyboard"
        if let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "VimKey") {
            let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)
            button.image = image.withSymbolConfiguration(config)
            button.image?.isTemplate = true
        }
        button.toolTip = hasExternal
            ? "VimKey · \(mode.badgeTitle)（已连接外接屏）"
            : "VimKey · \(mode.badgeTitle)（单屏待机）"
    }

    private func configureButton() {
        guard let button = statusItem.button else { return }
        if let image = NSImage(systemSymbolName: "keyboard", accessibilityDescription: "VimKey") {
            let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)
            button.image = image.withSymbolConfiguration(config)
            button.image?.isTemplate = true
        }
    }

    public func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        guard let controller else { return }

        // Header status
        let statusItemTitle = controller.displayTopology.statusSummary
        let statusEntry = NSMenuItem(title: statusItemTitle, action: nil, keyEquivalent: "")
        statusEntry.isEnabled = false
        menu.addItem(statusEntry)

        let modeEntry = NSMenuItem(
            title: "当前 Vim 模式：\(controller.snapshot.mode.badgeTitle)（\(controller.snapshot.mode.chineseName)）",
            action: nil,
            keyEquivalent: ""
        )
        modeEntry.isEnabled = false
        menu.addItem(modeEntry)

        menu.addItem(.separator())

        // Visibility / Preview toggle
        if controller.displayTopology.shouldAutoShowOnBuiltIn {
            let toggleTitle = controller.isWindowVisible ? "暂时隐藏副屏提示器" : "在 Mac 原生屏显示提示器"
            let item = NSMenuItem(title: toggleTitle, action: #selector(toggleExternalVisibility), keyEquivalent: "v")
            item.target = self
            menu.addItem(item)
        } else {
            let previewTitle = controller.singleScreenPreviewEnabled ? "退出单屏预览 / 练习模式" : "开启单屏预览 / 练习模式"
            let item = NSMenuItem(title: previewTitle, action: #selector(toggleSingleScreenPreview), keyEquivalent: "p")
            item.target = self
            item.state = controller.singleScreenPreviewEnabled ? .on : .off
            menu.addItem(item)
        }

        // Display style items
        menu.addItem(.separator())

        let notchItem = NSMenuItem(title: "窗口形态：灵动刘海（非编辑器自动缩回）", action: #selector(selectNotchIsland), keyEquivalent: "1")
        notchItem.target = self
        notchItem.state = controller.displayStyle == .notchIsland ? .on : .off
        menu.addItem(notchItem)

        let floatingItem = NSMenuItem(title: "窗口形态：悬浮玻璃面板", action: #selector(selectFloating), keyEquivalent: "2")
        floatingItem.target = self
        floatingItem.state = controller.displayStyle == .floating ? .on : .off
        menu.addItem(floatingItem)

        let immersiveItem = NSMenuItem(title: "窗口形态：沉浸全屏", action: #selector(selectImmersive), keyEquivalent: "3")
        immersiveItem.target = self
        immersiveItem.state = controller.displayStyle == .immersive ? .on : .off
        menu.addItem(immersiveItem)

        if controller.isWindowVisible {
            let notchToggleTitle = controller.isCollapsedInNotch ? "从刘海屏展开界面" : "立即缩回上方刘海屏"
            let notchToggle = NSMenuItem(title: notchToggleTitle, action: #selector(toggleNotchCollapse), keyEquivalent: "n")
            notchToggle.target = self
            menu.addItem(notchToggle)
        }

        // Practice keyboard input toggle
        menu.addItem(.separator())
        let practiceItem = NSMenuItem(
            title: "本地练习输入（无需辅助功能即可打字测试）",
            action: #selector(togglePracticeInput),
            keyEquivalent: "t"
        )
        practiceItem.target = self
        practiceItem.state = controller.localPracticeInputEnabled ? .on : .off
        menu.addItem(practiceItem)

        let resetItem = NSMenuItem(title: "重置为 Normal 模式", action: #selector(resetNormal), keyEquivalent: "r")
        resetItem.target = self
        menu.addItem(resetItem)

        // Accessibility permission status
        menu.addItem(.separator())
        switch controller.monitorStatus {
        case .active(let backend):
            let okItem = NSMenuItem(title: "✓ 全局按键监听已就绪 (\(backend))", action: nil, keyEquivalent: "")
            okItem.isEnabled = false
            menu.addItem(okItem)
        case .needsAccessibilityPermission:
            let permItem = NSMenuItem(title: "授权「辅助功能」开启全局监听…", action: #selector(openAccessibility), keyEquivalent: "")
            permItem.target = self
            menu.addItem(permItem)
            let recheckItem = NSMenuItem(title: "立即重新检测权限", action: #selector(recheckPermission), keyEquivalent: "")
            recheckItem.target = self
            menu.addItem(recheckItem)
        case .needsInputMonitoringOrReadd:
            let permItem = NSMenuItem(title: "打开「输入监控」设置…", action: #selector(openInputMonitoring), keyEquivalent: "")
            permItem.target = self
            menu.addItem(permItem)
            let recheckItem = NSMenuItem(title: "立即重新检测权限", action: #selector(recheckPermission), keyEquivalent: "")
            recheckItem.target = self
            menu.addItem(recheckItem)
        }

        menu.addItem(.separator())
        let quitItem = NSMenuItem(title: "退出 VimKey", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
    }

    @objc private func toggleExternalVisibility() {
        controller?.toggleExternalDisplayVisibility()
    }

    @objc private func toggleSingleScreenPreview() {
        controller?.toggleSingleScreenPreview()
    }

    @objc private func selectNotchIsland() {
        controller?.setDisplayStyle(.notchIsland)
    }

    @objc private func selectImmersive() {
        controller?.setDisplayStyle(.immersive)
    }

    @objc private func selectFloating() {
        controller?.setDisplayStyle(.floating)
    }

    @objc private func toggleNotchCollapse() {
        controller?.toggleNotchCollapse()
    }

    @objc private func togglePracticeInput() {
        controller?.toggleLocalPracticeInput()
    }

    @objc private func resetNormal() {
        controller?.resetToNormal()
    }

    @objc private func openAccessibility() {
        controller?.requestAccessibilityPermission()
    }

    @objc private func openInputMonitoring() {
        controller?.openInputMonitoringSettings()
    }

    @objc private func recheckPermission() {
        controller?.recheckPermissionNow()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
