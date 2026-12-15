import SwiftUI
import VimKeyCore

public struct KeyboardDeckView: View {
    @ObservedObject public var controller: AppController
    @ObservedObject public var interaction: KeyboardInteractionState
    @Environment(\.colorScheme) private var colorScheme

    private let keySpacing: CGFloat = 6

    public init(controller: AppController) {
        self.controller = controller
        self.interaction = controller.interaction
    }

    public var body: some View {
        let snapshot = controller.snapshot

        GeometryReader { outerGeo in
            let deckPadding: CGFloat = 16
            let innerWidth = max(360, outerGeo.size.width - deckPadding * 2)
            let actualUnit = (innerWidth - keySpacing * 13) / CGFloat(MacBookKeyboardLayout.totalUnits)
            let totalRowWidth = actualUnit * CGFloat(MacBookKeyboardLayout.totalUnits) + keySpacing * 13
            let maxRowHeightForScreen = max(40, (outerGeo.size.height - 152) / 5.70)
            let rowHeight = max(44, min(actualUnit * 1.12, maxRowHeightForScreen))
            let topBarHeight = max(30, rowHeight * 0.65)
            let exactDeckHeight = topBarHeight + rowHeight * 5 + keySpacing * 5 + deckPadding * 2

            VStack(alignment: .leading, spacing: 12) {
                Spacer(minLength: 0)

                // Cohesive Header anchored directly above the sculpted keyboard chassis
                HStack(spacing: 10) {
                    Label {
                        Text("交互键盘视图")
                            .font(.system(size: 13, weight: .semibold))
                    } icon: {
                        Image(systemName: "keyboard")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    HStack(spacing: 6) {
                        Text("快速体验:")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.tertiary)

                        quickTryChip("6", tokens: [.escape, .char("6")], color: AppleTheme.color(for: .count))
                        quickTryChip("6d", tokens: [.escape, .char("6"), .char("d")], color: AppleTheme.color(for: .operatorEdit))
                        quickTryChip("di", tokens: [.escape, .char("d"), .char("i")], color: AppleTheme.color(for: .textObject))
                        quickTryChip("g", tokens: [.escape, .char("g")], color: AppleTheme.color(for: .prefix))
                        quickTryChip("z", tokens: [.escape, .char("z")], color: AppleTheme.color(for: .window))
                        quickTryChip("⌃W", tokens: [.escape, .ctrl("w")], color: AppleTheme.color(for: .action))
                    }
                }
                .padding(.horizontal, 4)

                // Sculpted MacBook Pro Keyboard Chassis
                VStack(spacing: keySpacing) {
                    HStack(spacing: keySpacing) {
                        keycapView(
                            spec: MacBookKeyboardLayout.escapeKey,
                            width: actualUnit * CGFloat(MacBookKeyboardLayout.escapeKey.widthUnits),
                            height: topBarHeight,
                            snapshot: snapshot
                        )

                        touchBarStrip(snapshot: snapshot, height: topBarHeight)
                    }
                    .frame(width: totalRowWidth)

                    ForEach(Array(MacBookKeyboardLayout.mainRows.enumerated()), id: \.offset) { _, row in
                        rowView(row: row, rowHeight: rowHeight, totalWidth: totalRowWidth, snapshot: snapshot)
                    }

                    bottomRowView(rowHeight: rowHeight, totalWidth: totalRowWidth, snapshot: snapshot)
                }
                .padding(deckPadding)
                .frame(maxWidth: .infinity)
                .frame(height: exactDeckHeight)
                .background {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(AppleTheme.keyboardDeckFill(colorScheme: colorScheme))
                        .overlay {
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .strokeBorder(AppleTheme.surfaceCardStroke(colorScheme: colorScheme), lineWidth: 1)
                        }
                        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.30 : 0.06), radius: 16, y: 6)
                }

                // Semantic Color Legend & Live Hover Key Inspector
                HStack(spacing: 12) {
                    hoveredKeyCaption(snapshot: snapshot)

                    Spacer(minLength: 8)

                    HStack(spacing: 12) {
                        legendDot(category: .motion, label: "移动")
                        legendDot(category: .operatorEdit, label: "删除/编辑")
                        legendDot(category: .textObject, label: "文本对象")
                        legendDot(category: .modeSwitch, label: "模式")
                        legendDot(category: .count, label: "计数")
                        legendDot(category: .prefix, label: "前缀")
                    }
                }
                .padding(.horizontal, 4)

                // Bottom Vim Grammar Quick Cheat Strip
                vimGrammarQuickStrip()

                Spacer(minLength: 0)
            }
        }
    }

    private func vimGrammarQuickStrip() -> some View {
        HStack(spacing: 10) {
            grammarMiniCard(
                formula: "计数 + 方向",
                example: "6↓ / 6w",
                caption: "重复移动 6 行或 6 个词",
                tokens: [.escape, .char("6")],
                color: AppleTheme.color(for: .motion)
            )
            grammarMiniCard(
                formula: "计数 + 动词 + 范围",
                example: "6dd / 6dw",
                caption: "批量删除 6 行或 6 个词",
                tokens: [.escape, .char("6"), .char("d")],
                color: AppleTheme.color(for: .operatorEdit)
            )
            grammarMiniCard(
                formula: "动词 + 文本对象",
                example: "di\" / ci(",
                caption: "精准编辑引号或括号内部",
                tokens: [.escape, .char("d"), .char("i")],
                color: AppleTheme.color(for: .textObject)
            )
        }
    }

    private func grammarMiniCard(
        formula: String,
        example: String,
        caption: String,
        tokens: [KeyToken],
        color: Color
    ) -> some View {
        Button {
            controller.simulateSequence(tokens)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(formula)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(color)
                    Spacer()
                    Text(example)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background {
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(color.opacity(colorScheme == .dark ? 0.18 : 0.12))
                        }
                }
                Text(caption)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8.5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(AppleTheme.surfaceCardFill(colorScheme: colorScheme))
                    .overlay {
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .strokeBorder(AppleTheme.surfaceCardStroke(colorScheme: colorScheme), lineWidth: 0.9)
                    }
            }
        }
        .buttonStyle(.plain)
    }

    private func rowView(
        row: [KeyboardKeySpec],
        rowHeight: CGFloat,
        totalWidth: CGFloat,
        snapshot: GrammarSnapshot
    ) -> some View {
        let gapTotal = keySpacing * CGFloat(row.count - 1)
        let available = max(100, totalWidth - gapTotal)
        let rowUnits = row.reduce(0.0) { $0 + $1.widthUnits }

        return HStack(spacing: keySpacing) {
            ForEach(row) { spec in
                let w = available * CGFloat(spec.widthUnits / rowUnits)
                keycapView(spec: spec, width: w, height: rowHeight, snapshot: snapshot)
            }
        }
        .frame(width: totalWidth)
    }

    private func bottomRowView(
        rowHeight: CGFloat,
        totalWidth: CGFloat,
        snapshot: GrammarSnapshot
    ) -> some View {
        let gapTotal = keySpacing * 9
        let available = max(100, totalWidth - gapTotal)
        let totalUnits = MacBookKeyboardLayout.totalUnits
        let arrowColWidth = available * CGFloat(1.0 / totalUnits)
        let halfArrowHeight = max(16, (rowHeight - 3) / 2.0)

        return HStack(spacing: keySpacing) {
            ForEach(MacBookKeyboardLayout.bottomLeftKeys) { spec in
                let w = available * CGFloat(spec.widthUnits / totalUnits)
                keycapView(spec: spec, width: w, height: rowHeight, snapshot: snapshot)
            }

            VStack(spacing: 0) {
                Spacer(minLength: 0)
                keycapView(
                    spec: MacBookKeyboardLayout.leftArrowKey,
                    width: arrowColWidth,
                    height: halfArrowHeight,
                    snapshot: snapshot,
                    compactArrow: true
                )
            }
            .frame(width: arrowColWidth, height: rowHeight)

            VStack(spacing: 3) {
                keycapView(
                    spec: MacBookKeyboardLayout.upArrowKey,
                    width: arrowColWidth,
                    height: halfArrowHeight,
                    snapshot: snapshot,
                    compactArrow: true
                )
                keycapView(
                    spec: MacBookKeyboardLayout.downArrowKey,
                    width: arrowColWidth,
                    height: halfArrowHeight,
                    snapshot: snapshot,
                    compactArrow: true
                )
            }
            .frame(width: arrowColWidth, height: rowHeight)

            VStack(spacing: 0) {
                Spacer(minLength: 0)
                keycapView(
                    spec: MacBookKeyboardLayout.rightArrowKey,
                    width: arrowColWidth,
                    height: halfArrowHeight,
                    snapshot: snapshot,
                    compactArrow: true
                )
            }
            .frame(width: arrowColWidth, height: rowHeight)
        }
        .frame(width: totalWidth)
    }

    private func touchBarStrip(snapshot: GrammarSnapshot, height: CGFloat) -> some View {
        HStack(spacing: 10) {
            HStack(spacing: 5) {
                modifierChip("⇧ Shift", active: snapshot.heldModifiers.contains(.shift))
                modifierChip("⌃ Ctrl", active: snapshot.heldModifiers.contains(.control))
                modifierChip("⌥ Opt", active: snapshot.heldModifiers.contains(.option))
                modifierChip("⌘ Cmd", active: snapshot.heldModifiers.contains(.command))
            }

            Spacer(minLength: 4)

            if !snapshot.sequenceText.isEmpty {
                HStack(spacing: 6) {
                    Text("已输入")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text(snapshot.sequenceText)
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(AppleTheme.color(for: snapshot.mode))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(
                            Capsule().fill(AppleTheme.color(for: snapshot.mode).opacity(0.18))
                        )
                }
            } else {
                Text("点击任意键帽可直接模拟输入 · 按住 ⌃ 查看 Control 快捷键层")
                    .font(.system(size: 11, weight: .regular))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .background {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(colorScheme == .dark ? Color.black.opacity(0.45) : Color.white.opacity(0.55))
                .overlay {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(AppleTheme.keycapBorder(colorScheme: colorScheme), lineWidth: 0.8)
                }
        }
    }

    private func modifierChip(_ text: String, active: Bool) -> some View {
        Text(text)
            .font(.system(size: 10, weight: active ? .semibold : .medium, design: .rounded))
            .foregroundStyle(active ? Color.white : .secondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(active ? Color(nsColor: .systemBlue) : Color.primary.opacity(0.06))
            }
            .animation(.easeOut(duration: 0.14), value: active)
    }

    private func quickTryChip(_ title: String, tokens: [KeyToken], color: Color) -> some View {
        Button {
            controller.simulateSequence(tokens)
        } label: {
            Text(title)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(color)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background {
                    Capsule()
                        .fill(color.opacity(colorScheme == .dark ? 0.18 : 0.12))
                        .overlay {
                            Capsule().strokeBorder(color.opacity(0.32), lineWidth: 0.8)
                        }
                }
        }
        .buttonStyle(.plain)
        .help("点击演示输入「\(title)」时的关联提示")
    }

    private func keycapView(
        spec: KeyboardKeySpec,
        width: CGFloat,
        height: CGFloat,
        snapshot: GrammarSnapshot,
        compactArrow: Bool = false
    ) -> some View {
        let visual = snapshot.keyHighlights[spec.id]
        let isPressed = interaction.activePressedKey == spec.id
            || (spec.id == .leftShift && snapshot.heldModifiers.contains(.shift))
            || (spec.id == .rightShift && snapshot.heldModifiers.contains(.shift))
            || (spec.id == .control && snapshot.heldModifiers.contains(.control))
            || (spec.id == .option && snapshot.heldModifiers.contains(.option))
            || (spec.id == .leftCommand && snapshot.heldModifiers.contains(.command))
        let isHoveredFromHint = interaction.hoveredHintKeys.contains(spec.id)
        let isHoveredDirectly = interaction.hoveredKeyboardKey == spec.id
        let isSequenceMember = snapshot.sequencePhysicalKeys.contains(spec.id)
        let shouldDim = snapshot.dimNonHighlightedKeys
            && visual == nil
            && !isPressed
            && !isSequenceMember
            && !isHoveredFromHint

        return EquatableKeycapCell(
            spec: spec,
            width: width,
            height: height,
            compactArrow: compactArrow,
            visual: visual,
            isPressed: isPressed,
            isSequenceMember: isSequenceMember,
            isHoveredFromHint: isHoveredFromHint,
            isHoveredDirectly: isHoveredDirectly,
            isDimmed: shouldDim,
            shiftHeld: snapshot.heldModifiers.contains(.shift),
            controlHeld: snapshot.heldModifiers.contains(.control),
            colorScheme: colorScheme
        )
        .equatable()
        .onHover { hovering in
            if hovering {
                if interaction.hoveredKeyboardKey != spec.id {
                    interaction.hoveredKeyboardKey = spec.id
                }
            } else if interaction.hoveredKeyboardKey == spec.id {
                interaction.hoveredKeyboardKey = nil
            }
        }
        .onTapGesture {
            triggerKeycapTap(spec: spec, visual: visual, snapshot: snapshot)
        }
    }

    private func triggerKeycapTap(spec: KeyboardKeySpec, visual: KeyboardKeyVisual?, snapshot: GrammarSnapshot) {
        if (snapshot.heldModifiers.contains(.control) || (visual?.requiresControl == true)),
           let letter = spec.id.baseLetter {
            controller.simulateKey(.ctrl(letter))
            return
        }
        if snapshot.heldModifiers.contains(.shift) || (visual?.requiresShift == true) {
            if let shifted = spec.shiftedToken {
                controller.simulateKey(shifted)
                return
            }
        }
        if let primary = spec.primaryToken {
            controller.simulateKey(primary)
        }
    }

    @ViewBuilder
    private func hoveredKeyCaption(snapshot: GrammarSnapshot) -> some View {
        if let hovered = interaction.hoveredKeyboardKey, let visual = snapshot.keyHighlights[hovered] {
            HStack(spacing: 6) {
                Circle()
                    .fill(AppleTheme.color(for: visual.category))
                    .frame(width: 7, height: 7)
                Text(visual.hintTitle)
                    .font(.system(size: 11.5, weight: .semibold))
                Text("· \(visual.hintDetail)")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .transition(.opacity)
        } else {
            Text(snapshot.dimNonHighlightedKeys ? "高亮按键为当前语法的推荐后继键（悬停右侧卡片可联动点亮）" : "高亮按键为当前模式的高频 Vim 入口键")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    private func legendDot(category: HintCategory, label: String) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(AppleTheme.color(for: category))
                .frame(width: 6.5, height: 6.5)
            Text(label)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.secondary)
        }
    }
}

private struct EquatableKeycapCell: View, Equatable {
    let spec: KeyboardKeySpec
    let width: CGFloat
    let height: CGFloat
    let compactArrow: Bool
    let visual: KeyboardKeyVisual?
    let isPressed: Bool
    let isSequenceMember: Bool
    let isHoveredFromHint: Bool
    let isHoveredDirectly: Bool
    let isDimmed: Bool
    let shiftHeld: Bool
    let controlHeld: Bool
    let colorScheme: ColorScheme

    private var isModifierKey: Bool {
        if case .modifier = spec.labelStyle { return true }
        return false
    }

    private var accentColor: Color? {
        if let visual { return AppleTheme.color(for: visual.category) }
        if isSequenceMember { return Color(nsColor: .systemOrange) }
        return nil
    }

    private var cornerRadius: CGFloat {
        compactArrow ? 5.5 : 9.0
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(backgroundFill)
                .shadow(
                    color: shadowColor,
                    radius: isPressed ? 0.5 : (isHoveredFromHint ? 8 : 2),
                    x: 0,
                    y: isPressed ? 0.5 : 1.5
                )

            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(borderColor, lineWidth: borderWidth)

            if !isPressed {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(colorScheme == .dark ? 0.16 : 0.72), .clear],
                            startPoint: .top,
                            endPoint: .center
                        ),
                        lineWidth: 0.7
                    )
            }

            keyContent
                .padding(.horizontal, compactArrow ? 3 : 5.5)
                .padding(.vertical, compactArrow ? 1.5 : 4)
        }
        .frame(width: width, height: height)
        .opacity(isDimmed ? 0.34 : 1.0)
        .scaleEffect(isPressed ? 0.94 : (isHoveredFromHint ? 1.045 : (isHoveredDirectly ? 1.02 : 1.0)))
        .offset(y: isPressed ? 1.5 : 0)
        .animation(.spring(response: 0.17, dampingFraction: 0.74), value: isPressed)
        .animation(.easeOut(duration: 0.15), value: isHoveredFromHint)
        .animation(.easeOut(duration: 0.17), value: isDimmed)
        .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    private var backgroundFill: Color {
        if isPressed {
            return (accentColor ?? Color(nsColor: .systemBlue)).opacity(0.92)
        }
        if isHoveredFromHint, let accent = accentColor {
            return accent.opacity(colorScheme == .dark ? 0.42 : 0.28)
        }
        if let visual {
            let accent = AppleTheme.color(for: visual.category)
            let strength: Double = visual.isPrimary
                ? (colorScheme == .dark ? 0.24 : 0.17)
                : (colorScheme == .dark ? 0.14 : 0.10)
            return accent.opacity(strength)
        }
        if isSequenceMember {
            return Color(nsColor: .systemOrange).opacity(colorScheme == .dark ? 0.28 : 0.18)
        }
        return isModifierKey
            ? AppleTheme.keycapModifierFill(colorScheme: colorScheme)
            : AppleTheme.keycapBaseFill(colorScheme: colorScheme)
    }

    private var borderColor: Color {
        if isPressed {
            return Color.white.opacity(0.68)
        }
        if isHoveredFromHint, let accent = accentColor {
            return accent.opacity(0.95)
        }
        if let visual {
            let accent = AppleTheme.color(for: visual.category)
            return accent.opacity(visual.isPrimary ? 0.74 : 0.42)
        }
        if isSequenceMember {
            return Color(nsColor: .systemOrange).opacity(0.84)
        }
        return AppleTheme.keycapBorder(colorScheme: colorScheme)
    }

    private var borderWidth: CGFloat {
        if isHoveredFromHint || isPressed { return 1.6 }
        if visual?.isPrimary == true || isSequenceMember { return 1.15 }
        return 0.75
    }

    private var shadowColor: Color {
        if isHoveredFromHint, let accent = accentColor {
            return accent.opacity(0.45)
        }
        return Color.black.opacity(colorScheme == .dark ? 0.45 : 0.14)
    }

    @ViewBuilder
    private var keyContent: some View {
        let primaryTextColor: Color = isPressed
            ? .white
            : (colorScheme == .dark ? Color.white.opacity(0.94) : Color.black.opacity(0.87))
        let secondaryTextColor: Color = isPressed
            ? Color.white.opacity(0.85)
            : Color.secondary

        switch spec.labelStyle {
        case .letter(let char):
            VStack(spacing: 1.5) {
                HStack(spacing: 2) {
                    if visual?.requiresShift == true && !isPressed {
                        Text("⇧")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(accentColor ?? .secondary)
                    } else if visual?.requiresControl == true && !isPressed {
                        Text("⌃")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(accentColor ?? .secondary)
                    }
                    Text(shiftHeld ? char.uppercased() : char)
                        .font(.system(size: max(13, min(17, height * 0.33)), weight: visual != nil ? .semibold : .medium, design: .rounded))
                        .foregroundStyle(primaryTextColor)
                }

                if let micro = visual?.microHint, !micro.isEmpty {
                    Text(micro)
                        .font(.system(size: max(8.5, min(10.5, height * 0.19)), weight: .semibold))
                        .foregroundStyle(isPressed ? .white : (accentColor ?? .secondary))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }

        case .dual(let primary, let shifted):
            // Clean 2-tier Apple keycap layout: subtle top-left shifted glyph + bold center primary + neat bottom micro-hint
            ZStack {
                VStack(spacing: 0) {
                    HStack {
                        Text(shifted)
                            .font(.system(size: max(8.5, min(10, height * 0.19)), weight: (shiftHeld || visual?.requiresShift == true) ? .bold : .regular, design: .rounded))
                            .foregroundStyle((shiftHeld || visual?.requiresShift == true) ? (accentColor ?? primaryTextColor) : secondaryTextColor)
                        Spacer(minLength: 0)
                    }
                    Spacer(minLength: 0)
                }

                VStack(spacing: 1) {
                    Text(primary)
                        .font(.system(size: max(12.5, min(15.5, height * 0.29)), weight: visual != nil ? .semibold : .medium, design: .rounded))
                        .foregroundStyle(primaryTextColor)
                        .padding(.top, 4)

                    if let micro = visual?.microHint, !micro.isEmpty {
                        Text(micro)
                            .font(.system(size: 8.5, weight: .semibold))
                            .foregroundStyle(isPressed ? .white : (accentColor ?? .secondary))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                }
            }

        case .modifier(let symbol, let label, let alignTrailing):
            VStack(alignment: alignTrailing ? .trailing : .leading, spacing: 1) {
                HStack(spacing: 0) {
                    if !alignTrailing {
                        if let symbol {
                            Text(symbol)
                                .font(.system(size: max(10, min(12.5, height * 0.24)), weight: .medium))
                                .foregroundStyle(secondaryTextColor)
                        }
                        Spacer(minLength: 0)
                        if let micro = visual?.microHint, !micro.isEmpty {
                            Text(micro)
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundStyle(isPressed ? .white : (accentColor ?? .secondary))
                        }
                    } else {
                        if let micro = visual?.microHint, !micro.isEmpty {
                            Text(micro)
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundStyle(isPressed ? .white : (accentColor ?? .secondary))
                        }
                        Spacer(minLength: 0)
                        if let symbol {
                            Text(symbol)
                                .font(.system(size: max(10, min(12.5, height * 0.24)), weight: .medium))
                                .foregroundStyle(secondaryTextColor)
                        }
                    }
                }
                Spacer(minLength: 0)
                Text(label)
                    .font(.system(size: max(8.5, min(10.5, height * 0.20)), weight: .medium, design: .rounded))
                    .foregroundStyle(primaryTextColor.opacity(0.86))
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignTrailing ? .bottomTrailing : .bottomLeading)

        case .symbolOnly(let symbol):
            if compactArrow {
                HStack(spacing: 2.5) {
                    Text(symbol)
                        .font(.system(size: max(9, min(11.5, height * 0.44)), weight: .semibold))
                        .foregroundStyle(isPressed ? .white : (visual != nil ? (accentColor ?? primaryTextColor) : primaryTextColor.opacity(0.84)))
                    if let micro = visual?.microHint, !micro.isEmpty {
                        Text(micro)
                            .font(.system(size: 8.5, weight: .bold, design: .rounded))
                            .foregroundStyle(isPressed ? .white : (accentColor ?? .secondary))
                            .lineLimit(1)
                    }
                }
            } else {
                Text(symbol)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(primaryTextColor)
            }
        }
    }
}
