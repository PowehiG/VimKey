import Foundation

public enum VimMode: String, CaseIterable, Sendable, Equatable, Identifiable {
    case normal
    case insert
    case visual
    case visualLine
    case visualBlock
    case command
    case searchForward
    case searchBackward
    case replace

    public var id: String { rawValue }

    public var badgeTitle: String {
        switch self {
        case .normal: return "NORMAL"
        case .insert: return "INSERT"
        case .visual: return "VISUAL"
        case .visualLine: return "V-LINE"
        case .visualBlock: return "V-BLOCK"
        case .command: return "COMMAND"
        case .searchForward: return "SEARCH /"
        case .searchBackward: return "SEARCH ?"
        case .replace: return "REPLACE"
        }
    }

    public var chineseName: String {
        switch self {
        case .normal: return "普通模式"
        case .insert: return "插入模式"
        case .visual: return "可视模式"
        case .visualLine: return "行可视模式"
        case .visualBlock: return "块可视模式"
        case .command: return "命令行模式"
        case .searchForward: return "向下搜索"
        case .searchBackward: return "向上搜索"
        case .replace: return "替换模式"
        }
    }

    public var isVisual: Bool {
        self == .visual || self == .visualLine || self == .visualBlock
    }

    public static var quickSwitchModes: [VimMode] {
        [.normal, .insert, .visual, .command]
    }
}

public struct ModifierSet: OptionSet, Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let shift = ModifierSet(rawValue: 1 << 0)
    public static let control = ModifierSet(rawValue: 1 << 1)
    public static let option = ModifierSet(rawValue: 1 << 2)
    public static let command = ModifierSet(rawValue: 1 << 3)
}

public enum HintCategory: String, Sendable, Hashable, CaseIterable {
    case motion
    case operatorEdit
    case textObject
    case modeSwitch
    case count
    case prefix
    case action
    case window

    public var displayName: String {
        switch self {
        case .motion: return "方向与移动"
        case .operatorEdit: return "删除与编辑"
        case .textObject: return "文本对象"
        case .modeSwitch: return "模式切换"
        case .count: return "计数"
        case .prefix: return "组合前缀"
        case .action: return "快捷动作"
        case .window: return "窗口与视图"
        }
    }
}

public enum PhysicalKeyID: String, CaseIterable, Sendable, Hashable {
    case escape
    case grave, digit1, digit2, digit3, digit4, digit5, digit6, digit7, digit8, digit9, digit0, minus, equal, delete
    case tab, q, w, e, r, t, y, u, i, o, p, leftBracket, rightBracket, backslash
    case capsLock, a, s, d, f, g, h, j, k, l, semicolon, quote, returnKey
    case leftShift, z, x, c, v, b, n, m, comma, period, slash, rightShift
    case fn, control, option, leftCommand, space, rightCommand, rightOption
    case leftArrow, upArrow, downArrow, rightArrow

    /// Maps macOS Carbon virtual key codes (ANSI US layout) to PhysicalKeyID.
    public static func from(keyCode: UInt16) -> PhysicalKeyID? {
        switch keyCode {
        case 53: return .escape
        case 50: return .grave
        case 18: return .digit1
        case 19: return .digit2
        case 20: return .digit3
        case 21: return .digit4
        case 23: return .digit5
        case 22: return .digit6
        case 26: return .digit7
        case 28: return .digit8
        case 25: return .digit9
        case 29: return .digit0
        case 27: return .minus
        case 24: return .equal
        case 51: return .delete
        case 48: return .tab
        case 12: return .q
        case 13: return .w
        case 14: return .e
        case 15: return .r
        case 17: return .t
        case 16: return .y
        case 32: return .u
        case 34: return .i
        case 31: return .o
        case 35: return .p
        case 33: return .leftBracket
        case 30: return .rightBracket
        case 42: return .backslash
        case 57: return .capsLock
        case 0: return .a
        case 1: return .s
        case 2: return .d
        case 3: return .f
        case 5: return .g
        case 4: return .h
        case 38: return .j
        case 40: return .k
        case 37: return .l
        case 41: return .semicolon
        case 39: return .quote
        case 36: return .returnKey
        case 56: return .leftShift
        case 6: return .z
        case 7: return .x
        case 8: return .c
        case 9: return .v
        case 11: return .b
        case 45: return .n
        case 46: return .m
        case 43: return .comma
        case 47: return .period
        case 44: return .slash
        case 60: return .rightShift
        case 63: return .fn
        case 59: return .control
        case 58: return .option
        case 55: return .leftCommand
        case 49: return .space
        case 54: return .rightCommand
        case 61: return .rightOption
        case 123: return .leftArrow
        case 124: return .rightArrow
        case 125: return .downArrow
        case 126: return .upArrow
        default: return nil
        }
    }

    /// Lowercase letter if this key is an alphabetic key.
    public var baseLetter: Character? {
        switch self {
        case .a: return "a"
        case .b: return "b"
        case .c: return "c"
        case .d: return "d"
        case .e: return "e"
        case .f: return "f"
        case .g: return "g"
        case .h: return "h"
        case .i: return "i"
        case .j: return "j"
        case .k: return "k"
        case .l: return "l"
        case .m: return "m"
        case .n: return "n"
        case .o: return "o"
        case .p: return "p"
        case .q: return "q"
        case .r: return "r"
        case .s: return "s"
        case .t: return "t"
        case .u: return "u"
        case .v: return "v"
        case .w: return "w"
        case .x: return "x"
        case .y: return "y"
        case .z: return "z"
        default: return nil
        }
    }

    /// Maps a printable ASCII character to its physical key and whether Shift is required.
    public static func mapping(for character: Character) -> (key: PhysicalKeyID, needsShift: Bool)? {
        switch character {
        case "`": return (.grave, false)
        case "~": return (.grave, true)
        case "1": return (.digit1, false)
        case "!": return (.digit1, true)
        case "2": return (.digit2, false)
        case "@": return (.digit2, true)
        case "3": return (.digit3, false)
        case "#": return (.digit3, true)
        case "4": return (.digit4, false)
        case "$": return (.digit4, true)
        case "5": return (.digit5, false)
        case "%": return (.digit5, true)
        case "6": return (.digit6, false)
        case "^": return (.digit6, true)
        case "7": return (.digit7, false)
        case "&": return (.digit7, true)
        case "8": return (.digit8, false)
        case "*": return (.digit8, true)
        case "9": return (.digit9, false)
        case "(": return (.digit9, true)
        case "0": return (.digit0, false)
        case ")": return (.digit0, true)
        case "-": return (.minus, false)
        case "_": return (.minus, true)
        case "=": return (.equal, false)
        case "+": return (.equal, true)
        case "[": return (.leftBracket, false)
        case "{": return (.leftBracket, true)
        case "]": return (.rightBracket, false)
        case "}": return (.rightBracket, true)
        case "\\": return (.backslash, false)
        case "|": return (.backslash, true)
        case ";": return (.semicolon, false)
        case ":": return (.semicolon, true)
        case "'": return (.quote, false)
        case "\"": return (.quote, true)
        case ",": return (.comma, false)
        case "<": return (.comma, true)
        case ".": return (.period, false)
        case ">": return (.period, true)
        case "/": return (.slash, false)
        case "?": return (.slash, true)
        case " ": return (.space, false)
        default:
            let lower = String(character).lowercased()
            if lower.count == 1, let first = lower.first, let letterKey = Self.letterKey(for: first) {
                return (letterKey, character.isUppercase)
            }
            return nil
        }
    }

    private static func letterKey(for lower: Character) -> PhysicalKeyID? {
        switch lower {
        case "a": return .a
        case "b": return .b
        case "c": return .c
        case "d": return .d
        case "e": return .e
        case "f": return .f
        case "g": return .g
        case "h": return .h
        case "i": return .i
        case "j": return .j
        case "k": return .k
        case "l": return .l
        case "m": return .m
        case "n": return .n
        case "o": return .o
        case "p": return .p
        case "q": return .q
        case "r": return .r
        case "s": return .s
        case "t": return .t
        case "u": return .u
        case "v": return .v
        case "w": return .w
        case "x": return .x
        case "y": return .y
        case "z": return .z
        default: return nil
        }
    }
}

public enum KeyToken: Sendable, Hashable {
    case char(Character)
    case ctrl(Character)
    case escape
    case enter
    case backspace
    case forwardDelete
    case tab
    case space
    case left
    case down
    case up
    case right

    public var displayText: String {
        switch self {
        case .char(let c): return String(c)
        case .ctrl(let c): return "⌃\(String(c).uppercased())"
        case .escape: return "Esc"
        case .enter: return "⏎"
        case .backspace: return "⌫"
        case .forwardDelete: return "⌦"
        case .tab: return "⇥"
        case .space: return "Space"
        case .left: return "←"
        case .down: return "↓"
        case .up: return "↑"
        case .right: return "→"
        }
    }

    public var compactSequenceText: String {
        switch self {
        case .char(let c): return String(c)
        case .ctrl(let c): return "<C-\(c)>"
        case .escape: return "<Esc>"
        case .enter: return "⏎"
        case .backspace: return "⌫"
        case .forwardDelete: return "⌦"
        case .tab: return "⇥"
        case .space: return "␣"
        case .left: return "←"
        case .down: return "↓"
        case .up: return "↑"
        case .right: return "→"
        }
    }

    public var physicalKey: PhysicalKeyID? {
        switch self {
        case .char(let c): return PhysicalKeyID.mapping(for: c)?.key
        case .ctrl(let c): return PhysicalKeyID.mapping(for: Character(String(c).lowercased()))?.key
        case .escape: return .escape
        case .enter: return .returnKey
        case .backspace, .forwardDelete: return .delete
        case .tab: return .tab
        case .space: return .space
        case .left: return .leftArrow
        case .down: return .downArrow
        case .up: return .upArrow
        case .right: return .rightArrow
        }
    }

    public var needsShift: Bool {
        if case .char(let c) = self {
            return PhysicalKeyID.mapping(for: c)?.needsShift ?? false
        }
        return false
    }
}

public struct FormulaSlot: Sendable, Equatable, Identifiable {
    public enum Status: Sendable, Equatable {
        case empty
        case active
        case filled
    }

    public let id: String
    public let label: String
    public let value: String
    public let status: Status
    public let category: HintCategory

    public init(id: String, label: String, value: String, status: Status, category: HintCategory) {
        self.id = id
        self.label = label
        self.value = value
        self.status = status
        self.category = category
    }
}

public struct KeyHint: Sendable, Equatable, Identifiable {
    public let id: String
    public let keyLabel: String
    public let title: String
    public let detail: String
    public let category: HintCategory
    public let priority: Int
    public let triggerTokens: [KeyToken]
    public let physicalKeys: [PhysicalKeyID]
    public let requiresShift: Bool
    public let requiresControl: Bool
    public let keycapMicroHint: String

    public init(
        id: String,
        keyLabel: String,
        title: String,
        detail: String,
        category: HintCategory,
        priority: Int = 50,
        triggerTokens: [KeyToken] = [],
        physicalKeys: [PhysicalKeyID] = [],
        requiresShift: Bool = false,
        requiresControl: Bool = false,
        keycapMicroHint: String = ""
    ) {
        self.id = id
        self.keyLabel = keyLabel
        self.title = title
        self.detail = detail
        self.category = category
        self.priority = priority
        self.triggerTokens = triggerTokens
        self.physicalKeys = physicalKeys
        self.requiresShift = requiresShift
        self.requiresControl = requiresControl
        self.keycapMicroHint = keycapMicroHint
    }
}

public struct HintGroup: Sendable, Equatable, Identifiable {
    public let id: String
    public let title: String
    public let subtitle: String?
    public let sfSymbol: String
    public let category: HintCategory
    public let hints: [KeyHint]

    public init(
        id: String,
        title: String,
        subtitle: String? = nil,
        sfSymbol: String,
        category: HintCategory,
        hints: [KeyHint]
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.sfSymbol = sfSymbol
        self.category = category
        self.hints = hints
    }
}

public struct KeyboardKeyVisual: Sendable, Equatable {
    public let category: HintCategory
    public let microHint: String
    public let requiresShift: Bool
    public let requiresControl: Bool
    public let isPrimary: Bool
    public let hintTitle: String
    public let hintDetail: String

    public init(
        category: HintCategory,
        microHint: String,
        requiresShift: Bool = false,
        requiresControl: Bool = false,
        isPrimary: Bool = true,
        hintTitle: String,
        hintDetail: String
    ) {
        self.category = category
        self.microHint = microHint
        self.requiresShift = requiresShift
        self.requiresControl = requiresControl
        self.isPrimary = isPrimary
        self.hintTitle = hintTitle
        self.hintDetail = hintDetail
    }
}

public struct CompletedCommand: Sendable, Equatable, Identifiable {
    public let id: UUID
    public let sequence: String
    public let summary: String
    public let category: HintCategory
    public let timestamp: Date

    public init(
        id: UUID = UUID(),
        sequence: String,
        summary: String,
        category: HintCategory,
        timestamp: Date = Date()
    ) {
        self.id = id
        self.sequence = sequence
        self.summary = summary
        self.category = category
        self.timestamp = timestamp
    }
}

public struct GrammarSnapshot: Sendable, Equatable {
    public let mode: VimMode
    public let sequenceTokens: [KeyToken]
    public let sequencePhysicalKeys: Set<PhysicalKeyID>
    public let sequenceText: String
    public let phaseBadge: String
    public let headline: String
    public let subheadline: String
    public let formulaSlots: [FormulaSlot]
    public let hintGroups: [HintGroup]
    public let keyHighlights: [PhysicalKeyID: KeyboardKeyVisual]
    public let dimNonHighlightedKeys: Bool
    public let heldModifiers: ModifierSet
    public let lastCompleted: CompletedCommand?
    public let recentHistory: [CompletedCommand]
    public let commandLineText: String

    public init(
        mode: VimMode,
        sequenceTokens: [KeyToken],
        sequenceText: String,
        phaseBadge: String,
        headline: String,
        subheadline: String,
        formulaSlots: [FormulaSlot],
        hintGroups: [HintGroup],
        keyHighlights: [PhysicalKeyID: KeyboardKeyVisual],
        dimNonHighlightedKeys: Bool,
        heldModifiers: ModifierSet,
        lastCompleted: CompletedCommand?,
        recentHistory: [CompletedCommand],
        commandLineText: String
    ) {
        self.mode = mode
        self.sequenceTokens = sequenceTokens
        self.sequencePhysicalKeys = Set(sequenceTokens.compactMap(\.physicalKey))
        self.sequenceText = sequenceText
        self.phaseBadge = phaseBadge
        self.headline = headline
        self.subheadline = subheadline
        self.formulaSlots = formulaSlots
        self.hintGroups = hintGroups
        self.keyHighlights = keyHighlights
        self.dimNonHighlightedKeys = dimNonHighlightedKeys
        self.heldModifiers = heldModifiers
        self.lastCompleted = lastCompleted
        self.recentHistory = recentHistory
        self.commandLineText = commandLineText
    }
}
