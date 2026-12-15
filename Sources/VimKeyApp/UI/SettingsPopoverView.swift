import SwiftUI

public struct SettingsPopoverView: View {
    @ObservedObject public var controller: AppController

    public init(controller: AppController) {
        self.controller = controller
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Title
            HStack {
                Label("VimKey 偏好设置", systemImage: "slider.horizontal.3")
                    .font(.system(size: 13.5, weight: .semibold))
                Spacer()
            }

            Divider()

            // Window Style (3 modes including 灵动刘海)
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

            // Always on Top option for expanded panel
            Toggle(isOn: $controller.floatingAlwaysOnTop) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("展开时置于窗口顶层")
                        .font(.system(size: 12.5, weight: .medium))
                    Text("关闭后可让其他应用窗口盖在 VimKey 上方")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
            }
            .toggleStyle(.switch)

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

            // Smart Editor App Filter + Auto Notch Retract
            VStack(alignment: .leading, spacing: 10) {
                Toggle(isOn: $controller.onlyMonitorEditors) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("仅在编辑器与终端中监听")
                            .font(.system(size: 12.5, weight: .medium))
                        Text("自动识别终端、VS Code、Cursor、Zed、IdeaVim 等")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)

                if controller.onlyMonitorEditors {
                    Toggle(isOn: $controller.autoRetractToNotch) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("切到其他应用时自动缩回刘海屏")
                                .font(.system(size: 12, weight: .medium))
                            Text("切回编辑器/终端时自动从刘海下放展开")
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .toggleStyle(.switch)
                    .padding(.leading, 8)
                }

                if controller.onlyMonitorEditors && !controller.frontmostAppName.isEmpty {
                    HStack {
                        Text("当前前台应用：\(controller.frontmostAppName)")
                            .font(.system(size: 11))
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
            }

            Divider()

            // Display & Accessibility Diagnostics
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: controller.displayTopology.hasExternalDisplay ? "display.2" : "laptopcomputer")
                        .foregroundStyle(.secondary)
                    Text(controller.displayTopology.statusSummary)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 6) {
                    Circle()
                        .fill(controller.isGlobalMonitorActive ? Color.green : Color.orange)
                        .frame(width: 7, height: 7)
                    Text(controller.isGlobalMonitorActive ? "全局按键监听：已授权并运行中" : "全局按键监听：待授权或需重新勾选")
                        .font(.system(size: 11))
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
        .frame(width: 340)
    }
}
