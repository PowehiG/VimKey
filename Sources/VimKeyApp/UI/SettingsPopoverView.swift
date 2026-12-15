import SwiftUI

public struct SettingsPopoverView: View {
    @ObservedObject public var controller: AppController

    public init(controller: AppController) {
        self.controller = controller
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Label("VimKey 偏好设置", systemImage: "slider.horizontal.3")
                    .font(.system(size: 13.5, weight: .semibold))
                Spacer()
                Text("⌃⌥V 收展")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.primary.opacity(0.07)))
            }

            Divider()

            // Window Style (3 modes)
            VStack(alignment: .leading, spacing: 6) {
                Text("原生屏窗口形态")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
                Picker("", selection: $controller.displayStyle) {
                    ForEach(CompanionDisplayStyle.allCases) { style in
                        Text(style.chineseLabel).tag(style)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            // Always on Top + Launch at Login
            VStack(alignment: .leading, spacing: 8) {
                Toggle(isOn: $controller.floatingAlwaysOnTop) {
                    VStack(alignment: .leading, spacing: 1.5) {
                        Text("展开时置于窗口顶层")
                            .font(.system(size: 12, weight: .medium))
                        Text("关闭后可让其他应用窗口盖在 VimKey 上方")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)

                Toggle(isOn: Binding(
                    get: { controller.launchAtLogin },
                    set: { controller.setLaunchAtLogin($0) }
                )) {
                    VStack(alignment: .leading, spacing: 1.5) {
                        Text("登录 macOS 时自动启动")
                            .font(.system(size: 12, weight: .medium))
                        Text("随系统启动并静默驻留菜单栏")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)
            }

            // Appearance Theme
            VStack(alignment: .leading, spacing: 6) {
                Text("界面外观")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
                Picker("", selection: $controller.themePreference) {
                    ForEach(ThemePreference.allCases) { pref in
                        Text(pref.chineseLabel).tag(pref)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            Divider()

            // Vim & Shortcut Preferences
            VStack(alignment: .leading, spacing: 8) {
                Toggle(isOn: $controller.recognizeInsertJKJJ) {
                    VStack(alignment: .leading, spacing: 1.5) {
                        Text("将 jk / jj 识别为退出插入模式")
                            .font(.system(size: 12, weight: .medium))
                        Text("适配常见 Vim / Neovim / VSCodeVim 快捷退出映射")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)

                Toggle(isOn: $controller.enableGlobalNotchHotkey) {
                    VStack(alignment: .leading, spacing: 1.5) {
                        Text("启用全局快捷键 ⌃⌥V 切换刘海收展")
                            .font(.system(size: 12, weight: .medium))
                        Text("任意应用中按 Control+Option+V 快速收起或展开")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)
            }

            Divider()

            // Smart Editor App Filter + Auto Notch Retract + Custom Allowlist
            VStack(alignment: .leading, spacing: 9) {
                Toggle(isOn: $controller.onlyMonitorEditors) {
                    VStack(alignment: .leading, spacing: 1.5) {
                        Text("仅在编辑器与终端中监听")
                            .font(.system(size: 12, weight: .medium))
                        Text("自动识别终端、VS Code、Cursor、Zed、IdeaVim 等")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)

                if controller.onlyMonitorEditors {
                    Toggle(isOn: $controller.autoRetractToNotch) {
                        VStack(alignment: .leading, spacing: 1.5) {
                            Text("切到其他应用时自动缩回刘海屏")
                                .font(.system(size: 11.5, weight: .medium))
                            Text("切回编辑器/终端时自动从刘海下放展开")
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .toggleStyle(.switch)
                    .padding(.leading, 8)
                }

                if controller.onlyMonitorEditors && !controller.frontmostAppName.isEmpty {
                    HStack {
                        Text("当前前台应用：\(controller.frontmostAppName)")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Spacer()
                        if !controller.isMonitoringCurrentApp {
                            Button("加入白名单") {
                                controller.allowCurrentFrontmostApp()
                            }
                            .controlSize(.small)
                        } else {
                            Text("已识别为编辑器")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(.green)
                        }
                    }
                }

                if !controller.customAllowedBundleIDs.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("自定义白名单应用")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.tertiary)
                        ForEach(Array(controller.customAllowedBundleIDs).sorted(), id: \.self) { bundleID in
                            HStack(spacing: 6) {
                                Text(controller.customAllowedAppNames[bundleID] ?? bundleID)
                                    .font(.system(size: 11))
                                    .lineLimit(1)
                                Spacer()
                                Button {
                                    controller.removeCustomAllowedApp(bundleID)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.system(size: 11))
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.05)))
                        }
                    }
                }
            }

            Divider()

            // Display & Accessibility Diagnostics
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Image(systemName: controller.displayTopology.hasExternalDisplay ? "display.2" : "laptopcomputer")
                        .foregroundStyle(.secondary)
                    Text(controller.displayTopology.statusSummary)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 6) {
                    Circle()
                        .fill(controller.isGlobalMonitorActive ? Color.green : Color.orange)
                        .frame(width: 7, height: 7)
                    Text(controller.isGlobalMonitorActive ? "全局按键监听：已授权并运行中" : "全局按键监听：待授权或需重新勾选")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                    Spacer()
                    if !controller.isGlobalMonitorActive {
                        Button("重检") {
                            controller.recheckPermissionNow()
                        }
                        .controlSize(.small)
                        Button("去授权") {
                            controller.requestAccessibilityPermission()
                        }
                        .controlSize(.small)
                    }
                }
            }
        }
        .padding(16)
        .frame(width: 350)
    }
}
