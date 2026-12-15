import SwiftUI
import VimKeyCore

public struct HintInspectorView: View {
    @ObservedObject public var controller: AppController
    @Environment(\.colorScheme) private var colorScheme

    public init(controller: AppController) {
        self.controller = controller
    }

    public var body: some View {
        let snapshot = controller.snapshot

        VStack(alignment: .leading, spacing: 10) {
            // 1. Live Sequence Composer & Formula Card
            composerHeaderCard(snapshot: snapshot)

            // 2. Last Completed Action Toast (if any)
            if let completed = snapshot.lastCompleted {
                completedBanner(completed)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            // 3. Contextual Hint Groups (Scrollable Bento Cards)
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 9) {
                    ForEach(snapshot.hintGroups) { group in
                        hintGroupCard(group)
                    }
                }
                .padding(.bottom, 4)
            }

            // 4. Compact Recent Command History Strip
            if !snapshot.recentHistory.isEmpty {
                recentHistoryStrip(snapshot.recentHistory)
            }
        }
        .animation(.spring(response: 0.28, dampingFraction: 0.84), value: snapshot.sequenceText)
        .animation(.spring(response: 0.28, dampingFraction: 0.84), value: snapshot.mode)
    }

    // MARK: - Composer Card

    private func composerHeaderCard(snapshot: GrammarSnapshot) -> some View {
        let modeColor = AppleTheme.color(for: snapshot.mode)

        return VStack(alignment: .leading, spacing: 10) {
            // Top badge row
            HStack(spacing: 8) {
                // Mode Pill
                HStack(spacing: 5) {
                    Circle()
                        .fill(modeColor)
                        .frame(width: 7, height: 7)
                    Text(snapshot.mode.badgeTitle)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(modeColor)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background {
                    Capsule().fill(modeColor.opacity(colorScheme == .dark ? 0.20 : 0.14))
                }

                // Phase Pill
                Text(snapshot.phaseBadge)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background {
                        Capsule().fill(Color.primary.opacity(0.06))
                    }

                Spacer()

                if !snapshot.sequenceTokens.isEmpty || snapshot.mode != .normal {
                    Button {
                        controller.resetToNormal()
                    } label: {
                        HStack(spacing: 3) {
                            Text("Esc")
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            Text("重置")
                                .font(.system(size: 11, weight: .medium))
                        }
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3.5)
                        .background {
                            Capsule().fill(Color.primary.opacity(0.07))
                        }
                    }
                    .buttonStyle(.plain)
                }
            }

            // Live Typed Sequence Tokens OR Command Line
            if !snapshot.commandLineText.isEmpty {
                HStack(spacing: 8) {
                    Text(snapshot.commandLineText)
                        .font(.system(size: 20, weight: .bold, design: .monospaced))
                        .foregroundStyle(modeColor)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(modeColor.opacity(0.75))
                        .frame(width: 2.5, height: 20)
                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(modeColor.opacity(colorScheme == .dark ? 0.14 : 0.09))
                }
            } else if !snapshot.sequenceTokens.isEmpty {
                HStack(spacing: 6) {
                    ForEach(Array(snapshot.sequenceTokens.enumerated()), id: \.offset) { idx, token in
                        if idx > 0 {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.tertiary)
                        }
                        Text(token.displayText)
                            .font(.system(size: 17, weight: .bold, design: .monospaced))
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(Color.primary.opacity(colorScheme == .dark ? 0.14 : 0.08))
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .strokeBorder(modeColor.opacity(0.55), lineWidth: 1)
                                    }
                            }
                    }

                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.tertiary)

                    // Next expected key slot pill
                    Text("?")
                        .font(.system(size: 15, weight: .bold, design: .monospaced))
                        .foregroundStyle(modeColor)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(modeColor.opacity(0.6), style: StrokeStyle(lineWidth: 1.2, dash: [4, 3]))
                        }

                    Spacer()
                }
            }

            // Headline + subheadline
            VStack(alignment: .leading, spacing: 3) {
                Text(snapshot.headline)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                Text(snapshot.subheadline)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Grammar Formula Slots ([ 计数 ] -> [ 操作符 ] -> [ 范围 / 对象 ])
            if !snapshot.formulaSlots.isEmpty {
                HStack(spacing: 6) {
                    ForEach(Array(snapshot.formulaSlots.enumerated()), id: \.element.id) { idx, slot in
                        if idx > 0 {
                            Image(systemName: "arrow.right")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(.quaternary)
                        }
                        formulaSlotChip(slot)
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(12)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(AppleTheme.surfaceCardFill(colorScheme: colorScheme))
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(AppleTheme.surfaceCardStroke(colorScheme: colorScheme), lineWidth: 1)
                }
        }
    }

    private func formulaSlotChip(_ slot: FormulaSlot) -> some View {
        let color = AppleTheme.color(for: slot.category)
        let isFilled = slot.status == .filled
        let isActive = slot.status == .active

        return VStack(alignment: .leading, spacing: 1) {
            Text(slot.label)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(isFilled || isActive ? color : .secondary)
            Text(slot.value)
                .font(.system(size: 11, weight: isFilled || isActive ? .semibold : .regular, design: .monospaced))
                .foregroundStyle(isFilled ? .primary : (isActive ? color : .secondary))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 9)
        .padding(.vertical, 5.5)
        .background {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(
                    isFilled
                        ? color.opacity(colorScheme == .dark ? 0.22 : 0.14)
                        : (isActive ? color.opacity(colorScheme == .dark ? 0.12 : 0.08) : Color.primary.opacity(0.04))
                )
                .overlay {
                    if isActive {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(color.opacity(0.6), lineWidth: 1)
                    } else if isFilled {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(color.opacity(0.35), lineWidth: 0.8)
                    }
                }
        }
    }

    // MARK: - Completed Toast

    private func completedBanner(_ item: CompletedCommand) -> some View {
        let color = AppleTheme.color(for: item.category)
        return HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 13))
                .foregroundStyle(color)

            Text(item.sequence)
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundStyle(color)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(color.opacity(0.16)))

            Text(item.summary)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.primary)
                .lineLimit(1)

            Spacer(minLength: 4)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(color.opacity(colorScheme == .dark ? 0.13 : 0.09))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(color.opacity(0.28), lineWidth: 0.8)
                }
        }
    }

    // MARK: - Hint Group Bento Card

    private func hintGroupCard(_ group: HintGroup) -> some View {
        let catColor = AppleTheme.color(for: group.category)

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Image(systemName: group.sfSymbol)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(catColor)
                    .frame(width: 20, height: 20)
                    .background {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(catColor.opacity(colorScheme == .dark ? 0.20 : 0.14))
                    }

                Text(group.title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.primary)

                if let subtitle = group.subtitle {
                    Text("· \(subtitle)")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()
            }

            VStack(spacing: 3.5) {
                ForEach(group.hints) { hint in
                    HintRowView(
                        hint: hint,
                        onHoverChanged: { hovering in
                            if hovering {
                                controller.hoveredHintKeys = Set(hint.physicalKeys)
                            } else if controller.hoveredHintKeys == Set(hint.physicalKeys) {
                                controller.hoveredHintKeys = []
                            }
                        },
                        onTap: {
                            if !hint.triggerTokens.isEmpty {
                                controller.simulateSequence(hint.triggerTokens)
                            }
                        }
                    )
                }
            }
        }
        .padding(10.5)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(AppleTheme.surfaceCardFill(colorScheme: colorScheme))
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(AppleTheme.surfaceCardStroke(colorScheme: colorScheme), lineWidth: 1)
                }
        }
    }

    // MARK: - Recent History

    private func recentHistoryStrip(_ history: [CompletedCommand]) -> some View {
        HStack(spacing: 6) {
            Text("最近:")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.tertiary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(history.prefix(5)) { item in
                        let c = AppleTheme.color(for: item.category)
                        HStack(spacing: 4) {
                            Text(item.sequence)
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(c)
                            Text(item.summary)
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background {
                            Capsule().fill(Color.primary.opacity(0.055))
                        }
                    }
                }
            }

            Button {
                controller.clearHistory()
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }
            .buttonStyle(.plain)
            .help("清空历史记录")
        }
        .padding(.horizontal, 4)
    }
}

private struct HintRowView: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovering: Bool = false

    let hint: KeyHint
    let onHoverChanged: (Bool) -> Void
    let onTap: () -> Void

    var body: some View {
        let color = AppleTheme.color(for: hint.category)

        HStack(alignment: .center, spacing: 10) {
            // Tactile Keycap Badge
            Text(hint.keyLabel)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(color)
                .padding(.horizontal, 6)
                .padding(.vertical, 3.5)
                .frame(minWidth: 48)
                .background {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(color.opacity(colorScheme == .dark ? 0.18 : 0.12))
                        .overlay {
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .strokeBorder(color.opacity(isHovering ? 0.72 : 0.30), lineWidth: 0.9)
                        }
                }

            VStack(alignment: .leading, spacing: 1) {
                Text(hint.title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text(hint.detail)
                    .font(.system(size: 10, design: .rounded))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 4)

            if !hint.triggerTokens.isEmpty && isHovering {
                Image(systemName: "arrow.turn.down.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(color.opacity(0.85))
                    .transition(.opacity)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isHovering ? Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.05) : Color.clear)
        }
        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.14)) {
                isHovering = hovering
            }
            onHoverChanged(hovering)
        }
        .onTapGesture {
            onTap()
        }
    }
}
