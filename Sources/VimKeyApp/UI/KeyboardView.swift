import SwiftUI
import VimKeyCore

public struct KeyboardDeckView: View {
    @ObservedObject public var controller: AppController
    @Environment(\.colorScheme) private var colorScheme

    private let keySpacing: CGFloat = 6

    public init(controller: AppController) {
        self.controller = controller
    }

    public var body: some View {
        let snapshot = controller.snapshot

        GeometryReader { outerGeo in
            let deckPadding: CGFloat = 16
            let innerWidth = max(360, outerGeo.size.width - deckPadding * 2)
            let actualUnit = (innerWidth - keySpacing * 13) / CGFloat(MacBookKeyboardLayout.totalUnits)
            let totalRowWidth = actualUnit * CGFloat(MacBookKeyboardLayout.totalUnits) + keySpacing * 13
            let maxRowHeightForScreen = max(38, (outerGeo.size.height - 160) / 5.70)
            let rowHeight = max(42, min(actualUnit * 1.05, maxRowHeightForScreen))
            let topBarHeight = max(30, rowHeight * 0.66)
            let exactDeckHeight = topBarHeight + rowHeight * 5 + keySpacing * 5 + deckPadding * 2

            VStack(alignment: .leading, spacing: 14) {
                // Header + Interactive Quick Demos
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

                Spacer(minLength: 0)

                // Snug Sculpted MacBook Pro Keyboard Chassis (zero dead vertical space!)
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
                        rowView(row: row, unitWidth: actualUnit, rowHeight: rowHeight, totalWidth: totalRowWidth, snapshot: snapshot)
                    }

                    bottomRowView(unitWidth: actualUnit, rowHeight: rowHeight, totalWidth: totalRowWidth, snapshot: snapshot)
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
                        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.28 : 0.06), radius: 14, y: 6)
                }

                // Semantic Color Legend & Hover Preview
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

                // Bottom Vim Grammar Quick Cheat Strip (uses space intentionally & cleanly)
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
            .padding(.vertical, 9)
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
        unitWidth: CGFloat,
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
        unitWidth: CGFloat,
        rowHeight: CGFloat,
        totalWidth: CGFloat,
        snapshot: GrammarSnapshot
    ) -> some View {
        // 7 left keys + 3 arrow columns = 10 columns -> 9 gaps
        let gapTotal = keySpacing * 9
        let available = max(100, totalWidth - gapTotal)
        let totalUnits = MacBookKeyboardLayout.totalUnits
        let arrowColWidth = available * CGFloat(1.0 / totalUnits)
        let halfArrowHeight = max(14, (rowHeight - 3) / 2.0)

        return HStack(spacing: keySpacing) {
            ForEach(MacBookKeyboardLayout.bottomLeftKeys) { spec in
                let w = available * CGFloat(spec.widthUnits / totalUnits)
                keycapView(spec: spec, width: w, height: rowHeight, snapshot: snapshot)
            }

            // Inverted-T Left Arrow (half-height bottom-aligned like modern MacBook Pro!)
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

            // Inverted-T Stacked Up / Down Arrows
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

            // Inverted-T Right Arrow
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
            // Modifier status pills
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
                Text("点击任意键帽可直接模拟 Vim 按键")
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
        let isPressed = controller.activePressedKey == spec.id
            || (spec.id == .leftShift && snapshot.heldModifiers.contains(.shift))
            || (spec.id == .rightShift && snapshot.heldModifiers.contains(.shift))
            || (spec.id == .control && snapshot.heldModifiers.contains(.control))
            || (spec.id == .option && snapshot.heldModifiers.contains(.option))
            || (spec.id == .leftCommand && snapshot.heldModifiers.contains(.command))
        let isHoveredFromHint = controller.hoveredHintKeys.contains(spec.id)
        let isHoveredDirectly = controller.hoveredKeyboardKey == spec.id
        let isSequenceMember = snapshot.sequenceTokens.contains(where: { $0.physicalKey == spec.id })
        let shouldDim = snapshot.dimNonHighlightedKeys
            && visual == nil
            && !isPressed
            && !isSequenceMember
            && !isHoveredFromHint

        return KeycapCell(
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
            controlHeld: snapshot.heldModifiers.contains(.control)
        )
        .onHover { hovering in
            if hovering {
                controller.hoveredKeyboardKey = spec.id
            } else if controller.hoveredKeyboardKey == spec.id {
                controller.hoveredKeyboardKey = nil
            }
        }
        .onTapGesture {
            triggerKeycapTap(spec: spec, visual: visual, snapshot: snapshot)
        }
    }

    private func triggerKeycapTap(spec: KeyboardKeySpec, visual: KeyboardKeyVisual?, snapshot: GrammarSnapshot) {
        // Support clicking Control + letter when in Control overlay, or Shift when hint requires Shift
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
        if let hovered = controller.hoveredKeyboardKey, let visual = snapshot.keyHighlights[hovered] {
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
            Text(snapshot.dimNonHighlightedKeys ? "高亮按键为当前语法的推荐后继键" : "高亮按键为当前模式的高频 Vim 入口键")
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

private struct KeycapCell: View {
    @Environment(\.colorScheme) private var colorScheme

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
        compactArrow ? 5.5 : 8.5
    }

    var body: some View {
        ZStack {
            // Base tactile keycap
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(backgroundFill)
                .shadow(
                    color: shadowColor,
                    radius: isPressed ? 0.5 : (isHoveredFromHint ? 8 : 2),
                    x: 0,
                    y: isPressed ? 0.5 : 1.5
                )

            // Semantic glow overlay & crisp border
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(borderColor, lineWidth: borderWidth)

            // Top specular bevel (Apple keycap feel)
            if !isPressed {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(colorScheme == .dark ? 0.16 : 0.7), .clear],
                            startPoint: .top,
                            endPoint: .center
                        ),
                        lineWidth: 0.7
                    )
            }

            // Key legends + micro-hint
            keyContent
                .padding(.horizontal, compactArrow ? 2 : 5)
                .padding(.vertical, compactArrow ? 1 : 4)
        }
        .frame(width: width, height: height)
        .opacity(isDimmed ? 0.34 : 1.0)
        .scaleEffect(isPressed ? 0.94 : (isHoveredFromHint ? 1.045 : (isHoveredDirectly ? 1.02 : 1.0)))
        .offset(y: isPressed ? 1.5 : 0)
        .animation(.spring(response: 0.18, dampingFraction: 0.72), value: isPressed)
        .animation(.easeOut(duration: 0.16), value: isHoveredFromHint)
        .animation(.easeOut(duration: 0.18), value: isDimmed)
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
            return Color.white.opacity(0.65)
        }
        if isHoveredFromHint, let accent = accentColor {
            return accent.opacity(0.95)
        }
        if let visual {
            let accent = AppleTheme.color(for: visual.category)
            return accent.opacity(visual.isPrimary ? 0.72 : 0.42)
        }
        if isSequenceMember {
            return Color(nsColor: .systemOrange).opacity(0.82)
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
            : (colorScheme == .dark ? Color.white.opacity(0.93) : Color.black.opacity(0.86))
        let secondaryTextColor: Color = isPressed
            ? Color.white.opacity(0.85)
            : Color.secondary

        switch spec.labelStyle {
        case .letter(let char):
            VStack(spacing: 1) {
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
                        .font(.system(size: max(12, min(16, height * 0.32)), weight: visual != nil ? .semibold : .medium, design: .rounded))
                        .foregroundStyle(primaryTextColor)
                }

                if let micro = visual?.microHint, !micro.isEmpty {
                    Text(micro)
                        .font(.system(size: max(8.5, min(10, height * 0.19)), weight: .semibold))
                        .foregroundStyle(isPressed ? .white : (accentColor ?? .secondary))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }

        case .dual(let primary, let shifted):
            VStack(spacing: 0) {
                Text(shifted)
                    .font(.system(size: max(8.5, min(10.5, height * 0.21)), weight: (shiftHeld || visual?.requiresShift == true) ? .bold : .regular, design: .rounded))
                    .foregroundStyle((shiftHeld || visual?.requiresShift == true) ? (accentColor ?? primaryTextColor) : secondaryTextColor)

                Text(primary)
                    .font(.system(size: max(11, min(14, height * 0.27)), weight: .medium, design: .rounded))
                    .foregroundStyle(primaryTextColor)

                if let micro = visual?.microHint, !micro.isEmpty {
                    Text(micro)
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(isPressed ? .white : (accentColor ?? .secondary))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }

        case .modifier(let symbol, let label, let alignTrailing):
            VStack(alignment: alignTrailing ? .trailing : .leading, spacing: 1) {
                if let symbol {
                    Text(symbol)
                        .font(.system(size: max(10, min(12.5, height * 0.24)), weight: .medium))
                        .foregroundStyle(secondaryTextColor)
                }
                Spacer(minLength: 0)
                HStack(spacing: 3) {
                    if !alignTrailing, let micro = visual?.microHint, !micro.isEmpty {
                        Text(micro)
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(isPressed ? .white : (accentColor ?? .secondary))
                    }
                    Text(label)
                        .font(.system(size: max(8.5, min(10, height * 0.20)), weight: .medium, design: .rounded))
                        .foregroundStyle(primaryTextColor.opacity(0.85))
                        .lineLimit(1)
                        .minimumScaleFactor(0.68)
                    if alignTrailing, let micro = visual?.microHint, !micro.isEmpty {
                        Text(micro)
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(isPressed ? .white : (accentColor ?? .secondary))
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignTrailing ? .bottomTrailing : .bottomLeading)

        case .symbolOnly(let symbol):
            if compactArrow {
                HStack(spacing: 2) {
                    Text(symbol)
                        .font(.system(size: max(8.5, min(11, height * 0.44)), weight: .semibold))
                        .foregroundStyle(isPressed ? .white : (visual != nil ? (accentColor ?? primaryTextColor) : primaryTextColor.opacity(0.82)))
                    if let micro = visual?.microHint, !micro.isEmpty {
                        Text(micro)
                            .font(.system(size: 8, weight: .bold, design: .rounded))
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
