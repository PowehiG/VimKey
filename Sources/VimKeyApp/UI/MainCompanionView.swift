import SwiftUI
import VimKeyCore

public struct MainCompanionView: View {
    @ObservedObject public var controller: AppController
    @Environment(\.colorScheme) private var colorScheme

    public init(controller: AppController) {
        self.controller = controller
    }

    public var body: some View {
        Group {
            if controller.isCollapsedInNotch {
                NotchIslandView(controller: controller)
                    .transition(.opacity)
            } else {
                expandedWorkspaceView
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.20), value: controller.isCollapsedInNotch)
        .preferredColorScheme(controller.themePreference.colorScheme)
    }

    private var expandedWorkspaceView: some View {
        let snapshot = controller.snapshot
        let modeColor = AppleTheme.color(for: snapshot.mode)
        let isFloating = controller.displayStyle == .floating
        let isNotchDrop = controller.displayStyle == .notchIsland
        let topCorner: CGFloat = (isNotchDrop && controller.notchMetrics.hasPhysicalNotch) ? 0 : (isFloating || isNotchDrop ? 26 : 0)
        let bottomCorner: CGFloat = (isFloating || isNotchDrop) ? 26 : 0

        return ZStack {
            AmbientGlassBackdrop(
                accentColor: modeColor,
                topCornerRadius: topCorner,
                bottomCornerRadius: bottomCorner
            )

            VStack(spacing: 14) {
                // Top macOS Glass Toolbar
                topBar(snapshot: snapshot)

                // Non-intrusive Accessibility Banner (only when needed)
                if !controller.isGlobalMonitorActive {
                    accessibilityBanner
                        .transition(.move(edge: .top).combined(with: .opacity))
                }

                // Main Split Area: Generous Left Keyboard (~70%) + Sleek Narrow Right Hint Sidebar (~30%)
                GeometryReader { geo in
                    let spacing: CGFloat = 16
                    let rightWidth = min(max(geo.size.width * 0.295, 315), 390)
                    let leftWidth = max(540, geo.size.width - spacing - rightWidth)

                    HStack(alignment: .top, spacing: spacing) {
                        KeyboardDeckView(controller: controller)
                            .frame(width: leftWidth, height: geo.size.height)

                        HintInspectorView(controller: controller)
                            .frame(width: rightWidth, height: geo.size.height)
                    }
                }
            }
            .padding(.top, isFloating ? 16 : controller.topSafeInset)
            .padding(.horizontal, isFloating || isNotchDrop ? 20 : 28)
            .padding(.bottom, isFloating || isNotchDrop ? 18 : 24)
        }
    }

    // MARK: - Top Toolbar

    private func topBar(snapshot: GrammarSnapshot) -> some View {
        HStack(spacing: 12) {
            // Brand + Live Status
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    AppleTheme.color(for: snapshot.mode),
                                    AppleTheme.color(for: snapshot.mode).opacity(0.72)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 28, height: 28)
                    Image(systemName: "command")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text("VimKey")
                            .font(.system(size: 14.5, weight: .bold, design: .rounded))
                        statusPill
                    }
                    Text(controller.displayTopology.hasExternalDisplay
                         ? "外接屏联动中 · 原生屏实时提示"
                         : "单屏预览模式 · 外接拓展屏时将自动唤醒")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 10)

            // Center Mode Switcher Pill (manual sync + live indicator)
            HStack(spacing: 3) {
                ForEach(VimMode.quickSwitchModes) { mode in
                    let isSelected = (snapshot.mode == mode) || (mode == .visual && snapshot.mode.isVisual)
                    let mColor = AppleTheme.color(for: mode)
                    Button {
                        controller.setVimMode(mode)
                    } label: {
                        Text(mode.badgeTitle)
                            .font(.system(size: 11, weight: isSelected ? .bold : .medium, design: .monospaced))
                            .foregroundStyle(isSelected ? .white : .secondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background {
                                if isSelected {
                                    Capsule().fill(mColor)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background {
                Capsule()
                    .fill(Color.primary.opacity(colorScheme == .dark ? 0.09 : 0.06))
                    .overlay {
                        Capsule().strokeBorder(AppleTheme.surfaceCardStroke(colorScheme: colorScheme), lineWidth: 0.8)
                    }
            }

            Spacer(minLength: 10)

            // Right Controls: Practice Input, Display Style Switch, Settings, Hide
            HStack(spacing: 8) {
                // Local Practice Keyboard Toggle
                Button {
                    controller.toggleLocalPracticeInput()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: controller.localPracticeInputEnabled ? "keyboard.badge.ellipsis.fill" : "keyboard.badge.ellipsis")
                            .font(.system(size: 11.5))
                        Text(controller.localPracticeInputEnabled ? "练习输入中" : "本地练习")
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .foregroundStyle(controller.localPracticeInputEnabled ? .white : .primary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background {
                        Capsule()
                            .fill(controller.localPracticeInputEnabled
                                  ? Color(nsColor: .systemBlue)
                                  : Color.primary.opacity(colorScheme == .dark ? 0.09 : 0.065))
                    }
                }
                .buttonStyle(.plain)
                .help("开启后可直接敲击键盘在当前窗口测试 Vim 语法提示（无需辅助功能权限）")

                // 3-Mode Display Style Switcher (灵动刘海 / 悬浮玻璃 / 沉浸全屏)
                Menu {
                    ForEach(CompanionDisplayStyle.allCases) { style in
                        Button {
                            controller.setDisplayStyle(style)
                        } label: {
                            HStack {
                                Label(style.chineseLabel, systemImage: style.sfSymbol)
                                if controller.displayStyle == style {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: controller.displayStyle.sfSymbol)
                            .font(.system(size: 11.5))
                        Text(controller.displayStyle.chineseLabel)
                            .font(.system(size: 11.5, weight: .medium))
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 8.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background {
                        Capsule()
                            .fill(Color.primary.opacity(colorScheme == .dark ? 0.09 : 0.065))
                            .overlay {
                                Capsule().strokeBorder(AppleTheme.surfaceCardStroke(colorScheme: colorScheme), lineWidth: 0.8)
                            }
                    }
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .help("切换窗口形态：灵动刘海 / 悬浮玻璃 / 沉浸全屏")

                // 1-Click Collapse into MacBook Notch Island
                Button {
                    controller.collapseToNotch()
                } label: {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                        .background {
                            Circle().fill(Color.primary.opacity(colorScheme == .dark ? 0.09 : 0.065))
                        }
                }
                .buttonStyle(.plain)
                .help("缩回上方刘海屏（全局快捷键 ⌃⌥V，不遮挡底层应用）")

                // Settings Popover
                Button {
                    controller.showSettingsPopover.toggle()
                } label: {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                        .background {
                            Circle().fill(Color.primary.opacity(colorScheme == .dark ? 0.09 : 0.065))
                        }
                }
                .buttonStyle(.plain)
                .popover(isPresented: $controller.showSettingsPopover, arrowEdge: .bottom) {
                    SettingsPopoverView(controller: controller)
                }

                // Hide to Menu Bar
                Button {
                    controller.hideCurrentWindow()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                        .background {
                            Circle().fill(Color.primary.opacity(colorScheme == .dark ? 0.09 : 0.065))
                        }
                }
                .buttonStyle(.plain)
                .help("收起到顶部菜单栏")
            }
        }
    }

    private var statusPill: some View {
        let dotColor: Color
        let label: String

        if controller.localPracticeInputEnabled {
            dotColor = Color(nsColor: .systemBlue)
            label = "本地练习输入"
        } else if controller.isGlobalMonitorActive {
            if controller.isMonitoringCurrentApp {
                dotColor = Color(nsColor: .systemGreen)
                label = controller.frontmostAppName.isEmpty ? "全局监听中" : "监听 · \(controller.frontmostAppName)"
            } else {
                dotColor = Color(nsColor: .systemOrange)
                label = "暂停 · \(controller.frontmostAppName)"
            }
        } else {
            dotColor = Color(nsColor: .systemOrange)
            label = "待授权全局监听"
        }

        return HStack(spacing: 4) {
            Circle()
                .fill(dotColor)
                .frame(width: 6, height: 6)
            Text(label)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 2)
        .background {
            Capsule().fill(Color.primary.opacity(0.06))
        }
    }

    private var accessibilityBanner: some View {
        let needsListen = (controller.monitorStatus == .needsInputMonitoringOrReadd)
        return HStack(spacing: 10) {
            Image(systemName: "hand.raised.fill")
                .font(.system(size: 13))
                .foregroundStyle(Color(nsColor: .systemOrange))

            Text(
                needsListen
                    ? "已检测到辅助功能，但监听未启动：请在「输入监控」中开启 VimKey，或在「辅助功能」中先减号移除旧项再重新添加。"
                    : "授权「辅助功能」后即可联动全编辑器（更新应用后若已勾选却未生效，请在列表中先点「-」移除再重新「+」添加）。"
            )
            .font(.system(size: 11.5))
            .foregroundStyle(.primary)
            .lineLimit(1)

            Spacer(minLength: 8)

            Button("重新检测") {
                controller.recheckPermissionNow()
            }
            .buttonStyle(.plain)
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(.primary)
            .padding(.horizontal, 9)
            .padding(.vertical, 4.5)
            .background {
                Capsule().fill(Color.primary.opacity(0.08))
            }

            if needsListen {
                Button("打开输入监控") {
                    controller.openInputMonitoringSettings()
                }
                .buttonStyle(.plain)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 11)
                .padding(.vertical, 5)
                .background {
                    Capsule().fill(Color(nsColor: .systemOrange))
                }
            } else {
                Button("打开辅助功能设置") {
                    controller.requestAccessibilityPermission()
                }
                .buttonStyle(.plain)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 11)
                .padding(.vertical, 5)
                .background {
                    Capsule().fill(Color(nsColor: .systemOrange))
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(nsColor: .systemOrange).opacity(colorScheme == .dark ? 0.14 : 0.10))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color(nsColor: .systemOrange).opacity(0.32), lineWidth: 0.9)
                }
        }
    }
}
