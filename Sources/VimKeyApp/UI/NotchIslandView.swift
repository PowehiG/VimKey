import SwiftUI
import VimKeyCore

/// Compact Dynamic-Island style pill seamlessly fused into the MacBook notch.
/// Shows mode & status in the left/right wings flanking the physical camera housing,
/// never obscuring underlying app windows. Clicking expands VimKey smoothly downward.
public struct NotchIslandView: View {
    @ObservedObject public var controller: AppController
    @State private var isHovering: Bool = false

    public init(controller: AppController) {
        self.controller = controller
    }

    public var body: some View {
        let snapshot = controller.snapshot
        let metrics = controller.notchMetrics
        let modeColor = AppleTheme.color(for: snapshot.mode)
        let isMonitoring = controller.isMonitoringCurrentApp && controller.isGlobalMonitorActive

        let shape = UnevenRoundedRectangle(
            topLeadingRadius: metrics.hasPhysicalNotch ? 0 : 16,
            bottomLeadingRadius: 16,
            bottomTrailingRadius: 16,
            topTrailingRadius: metrics.hasPhysicalNotch ? 0 : 16,
            style: .continuous
        )

        HStack(spacing: 0) {
            // Left Wing (to the left of the physical MacBook camera notch)
            HStack(spacing: 6) {
                Circle()
                    .fill(isMonitoring ? modeColor : Color.orange.opacity(0.85))
                    .frame(width: 7, height: 7)
                    .shadow(color: (isMonitoring ? modeColor : Color.orange).opacity(0.75), radius: 3)

                if !snapshot.sequenceText.isEmpty {
                    Text(snapshot.sequenceText)
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color.white)
                } else {
                    Text(snapshot.mode.badgeTitle)
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color.white.opacity(0.92))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 14)

            // Center Span reserved strictly for the physical MacBook camera notch
            if metrics.hasPhysicalNotch {
                Color.clear
                    .frame(width: metrics.notchWidth)
            } else {
                Spacer(minLength: 10)
            }

            // Right Wing (to the right of the physical MacBook camera notch)
            HStack(spacing: 5) {
                Text(rightWingLabel)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(Color.white.opacity(isHovering ? 0.96 : 0.70))
                    .lineLimit(1)
                    .truncationMode(.tail)

                Image(systemName: "chevron.down")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(Color.white.opacity(isHovering ? 1.0 : 0.68))
                    .offset(y: isHovering ? 1 : 0)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.trailing, 14)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            shape
                .fill(Color.black.opacity(metrics.hasPhysicalNotch ? 0.98 : 0.92))
                .overlay {
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.clear,
                                Color.white.opacity(isHovering ? 0.30 : 0.15)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.9
                    )
                }
                .shadow(color: Color.black.opacity(isHovering ? 0.50 : 0.30), radius: isHovering ? 12 : 6, y: 3)
        }
        .clipShape(shape)
        .contentShape(shape)
        .onHover { hovering in
            withAnimation(.spring(response: 0.22, dampingFraction: 0.78)) {
                isHovering = hovering
            }
        }
        .onTapGesture {
            controller.expandFromNotch()
        }
        .contextMenu {
            Button("展开 VimKey (⌃⌥V)") {
                controller.expandFromNotch()
            }
            if controller.onlyMonitorEditors && !controller.isMonitoringCurrentApp && !controller.frontmostAppName.isEmpty {
                Button("将「\(controller.frontmostAppName)」加入编辑器白名单") {
                    controller.allowCurrentFrontmostApp()
                }
            }
            Divider()
            ForEach(CompanionDisplayStyle.allCases) { style in
                Button("切换为：\(style.chineseLabel)") {
                    controller.setDisplayStyle(style)
                }
            }
            Divider()
            Button("隐藏到菜单栏") {
                controller.hideCurrentWindow()
            }
        }
        .help("点击或按 ⌃⌥V 从刘海屏展开 VimKey（右键可快捷操作）")
    }

    private var rightWingLabel: String {
        if isHovering {
            return "展开 ⌃⌥V"
        }
        if !controller.frontmostAppName.isEmpty && !controller.isMonitoringCurrentApp {
            return controller.frontmostAppName
        }
        return "已收起"
    }
}
