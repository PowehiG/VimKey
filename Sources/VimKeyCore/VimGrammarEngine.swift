import Foundation

public struct VimGrammarEngine: Sendable {
    public enum PendingOperator: String, Sendable, Equatable {
        case delete = "d"
        case change = "c"
        case yank = "y"
        case indentRight = ">"
        case indentLeft = "<"
        case autoFormat = "="
        case lowercase = "gu"
        case uppercase = "gU"
        case toggleCase = "g~"

        public var chineseVerb: String {
            switch self {
            case .delete: return "删除"
            case .change: return "修改"
            case .yank: return "复制"
            case .indentRight: return "向右缩进"
            case .indentLeft: return "向左缩进"
            case .autoFormat: return "自动对齐"
            case .lowercase: return "转为小写"
            case .uppercase: return "转为大写"
            case .toggleCase: return "翻转大小写"
            }
        }

        public var doubleLineChar: Character? {
            switch self {
            case .delete: return "d"
            case .change: return "c"
            case .yank: return "y"
            case .indentRight: return ">"
            case .indentLeft: return "<"
            case .autoFormat: return "="
            case .lowercase: return "u"
            case .uppercase: return "U"
            case .toggleCase: return "~"
            }
        }

        public var entersInsertMode: Bool {
            self == .change
        }

        public var lineActionExample: String {
            switch self {
            case .delete: return "dd"
            case .change: return "cc"
            case .yank: return "yy"
            case .indentRight: return ">>"
            case .indentLeft: return "<<"
            case .autoFormat: return "=="
            case .lowercase: return "guu"
            case .uppercase: return "gUU"
            case .toggleCase: return "g~~"
            }
        }
    }

    public enum CharFindKind: String, Sendable, Equatable {
        case forwardTo = "f"
        case backwardTo = "F"
        case forwardTill = "t"
        case backwardTill = "T"

        public var chineseDescription: String {
            switch self {
            case .forwardTo: return "向右跳到目标字符上"
            case .backwardTo: return "向左跳到目标字符上"
            case .forwardTill: return "向右跳到目标字符前"
            case .backwardTill: return "向左跳到目标字符后"
            }
        }
    }

    public enum PendingPrefix: Sendable, Equatable {
        case register
        case textObject(inner: Bool)
        case charFind(CharFindKind)
        case gPrefix
        case zPrefix
        case bracketPrefix(open: Bool)
        case markSet
        case markJump(exact: Bool)
        case replaceChar
        case macroRecord
        case macroPlay
        case ctrlW
    }

    public private(set) var mode: VimMode = .normal
    public private(set) var register: Character? = nil
    public private(set) var count1: String = ""
    public private(set) var pendingOperator: PendingOperator? = nil
    public private(set) var count2: String = ""
    public private(set) var pendingPrefix: PendingPrefix? = nil
    public var recognizeInsertJKJJ: Bool = true
    public private(set) var sequenceTokens: [KeyToken] = []
    public private(set) var commandLineText: String = ""
    public private(set) var heldModifiers: ModifierSet = []
    public private(set) var lastCompleted: CompletedCommand? = nil
    public private(set) var recentHistory: [CompletedCommand] = []

    private var lastInsertChar: Character? = nil
    private var lastInsertTimestamp: Date? = nil
    private let insertChordWindow: TimeInterval = 0.35

    public init() {}

    @discardableResult
    public mutating func setHeldModifiers(_ modifiers: ModifierSet) -> Bool {
        guard heldModifiers != modifiers else { return false }
        heldModifiers = modifiers
        return true
    }

    public mutating func setMode(_ newMode: VimMode) {
        mode = newMode
        clearPendingSequence()
        lastInsertChar = nil
        lastInsertTimestamp = nil
        if newMode == .command {
            commandLineText = ":"
        } else if newMode == .searchForward {
            commandLineText = "/"
        } else if newMode == .searchBackward {
            commandLineText = "?"
        } else {
            commandLineText = ""
        }
    }

    public mutating func resetToNormal() {
        mode = .normal
        clearPendingSequence()
        commandLineText = ""
        lastInsertChar = nil
        lastInsertTimestamp = nil
    }

    public mutating func clearPendingSequence() {
        register = nil
        count1 = ""
        pendingOperator = nil
        count2 = ""
        pendingPrefix = nil
        sequenceTokens = []
    }

    public mutating func clearHistory() {
        lastCompleted = nil
        recentHistory = []
    }

    /// Processes a Vim keystroke and returns `true` only if grammar state changed
    /// (allowing the UI to skip expensive snapshot rebuilds during rapid Insert typing).
    @discardableResult
    public mutating func process(_ token: KeyToken, now: Date = Date()) -> Bool {
        // Esc or Ctrl+[ universally returns to Normal mode and cancels pending sequence
        if token == .escape || token == .ctrl("[") || token == .ctrl("c") {
            let hadPending = !sequenceTokens.isEmpty || mode != .normal
            if hadPending {
                let reason = (mode == .normal) ? "取消未完成的序列" : "返回 Normal 普通模式"
                recordCompletion(sequence: token.displayText, summary: reason, category: .modeSwitch)
            }
            resetToNormal()
            return hadPending
        }

        switch mode {
        case .normal:
            handleNormal(token)
            return true
        case .insert:
            return handleInsert(token, now: now)
        case .replace:
            return handleReplace(token)
        case .visual, .visualLine, .visualBlock:
            handleVisual(token)
            return true
        case .command, .searchForward, .searchBackward:
            handleCommandLine(token)
            return true
        }
    }

    // MARK: - Mode Handlers

    private mutating func handleInsert(_ token: KeyToken, now: Date) -> Bool {
        if recognizeInsertJKJJ, case .char(let c) = token {
            if let prev = lastInsertChar,
               let prevTime = lastInsertTimestamp,
               prev == "j",
               (c == "k" || c == "j"),
               now.timeIntervalSince(prevTime) <= insertChordWindow {
                let chord = "\(prev)\(c)"
                recordCompletion(sequence: chord, summary: "快捷退出插入模式，返回 Normal", category: .modeSwitch)
                resetToNormal()
                return true
            }
            lastInsertChar = c
            lastInsertTimestamp = now
            return false
        }

        lastInsertChar = nil
        lastInsertTimestamp = nil

        switch token {
        case .ctrl("w"):
            recordCompletion(sequence: "⌃W", summary: "插入模式：删除光标前一个单词", category: .operatorEdit)
            return true
        case .ctrl("u"):
            recordCompletion(sequence: "⌃U", summary: "插入模式：删除到当前行首", category: .operatorEdit)
            return true
        case .ctrl("o"):
            recordCompletion(sequence: "⌃O", summary: "临时切回 Normal 执行单条命令", category: .modeSwitch)
            return true
        case .ctrl("r"):
            recordCompletion(sequence: "⌃R", summary: "插入寄存器内容", category: .action)
            return true
        case .ctrl("n"), .ctrl("p"):
            recordCompletion(sequence: token.displayText, summary: "触发关键字自动补全", category: .action)
            return true
        default:
            return false
        }
    }

    private mutating func handleReplace(_ token: KeyToken) -> Bool {
        if token == .backspace {
            recordCompletion(sequence: "⌫", summary: "恢复上一处被覆盖的字符", category: .operatorEdit)
            return true
        }
        return false
    }

    private mutating func handleCommandLine(_ token: KeyToken) {
        switch token {
        case .enter:
            let cmd = commandLineText
            let summary = summarizeCommandLine(cmd)
            recordCompletion(sequence: cmd, summary: summary, category: .action)
            resetToNormal()
        case .backspace:
            if commandLineText.count > 1 {
                commandLineText.removeLast()
            } else {
                resetToNormal()
            }
        case .space:
            commandLineText.append(" ")
        case .char(let c):
            commandLineText.append(c)
        default:
            break
        }
    }

    private mutating func handleVisual(_ token: KeyToken) {
        if let prefix = pendingPrefix {
            handleVisualPendingPrefix(prefix, token: token)
            return
        }

        // Digits accumulate count inside Visual mode (unless "0" with empty count -> line start)
        if case .char(let c) = token, c.isASCII, c.isNumber {
            if c != "0" || !count1.isEmpty {
                count1.append(c)
                sequenceTokens.append(token)
                return
            }
        }

        // Toggle visual variants or exit
        if case .char(let c) = token {
            if c == "v" && mode == .visual {
                recordCompletion(sequence: "v", summary: "退出可视模式", category: .modeSwitch)
                resetToNormal()
                return
            }
            if c == "V" && mode == .visualLine {
                recordCompletion(sequence: "V", summary: "退出行可视模式", category: .modeSwitch)
                resetToNormal()
                return
            }
            if c == "v" {
                mode = .visual
                clearPendingSequence()
                return
            }
            if c == "V" {
                mode = .visualLine
                clearPendingSequence()
                return
            }
        }
        if token == .ctrl("v") {
            if mode == .visualBlock {
                recordCompletion(sequence: "⌃V", summary: "退出块可视模式", category: .modeSwitch)
                resetToNormal()
            } else {
                mode = .visualBlock
                clearPendingSequence()
            }
            return
        }

        // Visual text object prefixes
        if case .char(let c) = token, c == "i" || c == "a" {
            pendingPrefix = .textObject(inner: c == "i")
            sequenceTokens.append(token)
            return
        }

        // Visual operators immediately act on selection and return to Normal/Insert
        if case .char(let c) = token {
            switch c {
            case "d", "x":
                finishVisualAction(token, summary: "删除选中区域", category: .operatorEdit, nextMode: .normal)
                return
            case "c", "s":
                finishVisualAction(token, summary: "修改选中区域并进入插入模式", category: .operatorEdit, nextMode: .insert)
                return
            case "y":
                finishVisualAction(token, summary: "复制选中区域", category: .operatorEdit, nextMode: .normal)
                return
            case "p", "P":
                finishVisualAction(token, summary: "用剪贴板替换选中区域", category: .action, nextMode: .normal)
                return
            case ">":
                finishVisualAction(token, summary: "将选中行向右缩进", category: .operatorEdit, nextMode: .normal)
                return
            case "<":
                finishVisualAction(token, summary: "将选中行向左缩进", category: .operatorEdit, nextMode: .normal)
                return
            case "=":
                finishVisualAction(token, summary: "自动格式化选中代码缩进", category: .operatorEdit, nextMode: .normal)
                return
            case "u":
                finishVisualAction(token, summary: "将选中区域转为小写", category: .operatorEdit, nextMode: .normal)
                return
            case "U":
                finishVisualAction(token, summary: "将选中区域转为大写", category: .operatorEdit, nextMode: .normal)
                return
            case "~":
                finishVisualAction(token, summary: "翻转选中区域大小写", category: .operatorEdit, nextMode: .normal)
                return
            case "J":
                finishVisualAction(token, summary: "合并选中行", category: .operatorEdit, nextMode: .normal)
                return
            case "o":
                recordCompletion(sequence: "o", summary: "切换选区首尾光标端点", category: .motion)
                clearPendingSequence()
                return
            case ":":
                mode = .command
                clearPendingSequence()
                commandLineText = ":'<,'>"
                return
            case "f", "F", "t", "T":
                if let kind = CharFindKind(rawValue: String(c)) {
                    pendingPrefix = .charFind(kind)
                    sequenceTokens.append(token)
                }
                return
            case "g":
                pendingPrefix = .gPrefix
                sequenceTokens.append(token)
                return
            default:
                break
            }
        }

        // Visual motions keep visual mode active
        if let motionDesc = describeMotion(token, count: effectiveCountNumber) {
            let seq = (sequenceTokens + [token]).map(\.compactSequenceText).joined()
            recordCompletion(sequence: seq, summary: "扩展选区：\(motionDesc)", category: .motion)
            clearPendingSequence()
        }
    }

    private mutating func handleVisualPendingPrefix(_ prefix: PendingPrefix, token: KeyToken) {
        switch prefix {
        case .textObject(let inner):
            if case .char(let c) = token, let objDesc = describeTextObject(c, inner: inner) {
                let seq = (sequenceTokens + [token]).map(\.compactSequenceText).joined()
                recordCompletion(sequence: seq, summary: "选中\(objDesc)", category: .textObject)
                clearPendingSequence()
                return
            }
            clearPendingSequence()
        case .charFind(let kind):
            if case .char(let c) = token {
                let seq = (sequenceTokens + [token]).map(\.compactSequenceText).joined()
                recordCompletion(sequence: seq, summary: "选区扩展：\(kind.chineseDescription)「\(c)」", category: .motion)
            }
            clearPendingSequence()
        case .gPrefix:
            if case .char(let c) = token, c == "g" {
                let seq = (sequenceTokens + [token]).map(\.compactSequenceText).joined()
                recordCompletion(sequence: seq, summary: "扩展选区到文件首行", category: .motion)
            }
            clearPendingSequence()
        default:
            clearPendingSequence()
        }
    }

    private mutating func finishVisualAction(_ token: KeyToken, summary: String, category: HintCategory, nextMode: VimMode) {
        let seq = (sequenceTokens + [token]).map(\.compactSequenceText).joined()
        recordCompletion(sequence: seq, summary: summary, category: category)
        mode = nextMode
        clearPendingSequence()
    }

    // MARK: - Normal Mode State Machine

    private mutating func handleNormal(_ token: KeyToken) {
        // 1. Handle active sub-prefixes first
        if let prefix = pendingPrefix {
            handleNormalPendingPrefix(prefix, token: token)
            return
        }

        // 2. If an operator is pending (e.g., `d`, `6d`, `y`, `c`, `>`, `gu`)
        if let op = pendingOperator {
            handleOperatorPending(op, token: token)
            return
        }

        // 3. Normal idle / register / count1 states
        if case .char(let c) = token {
            // Register prefix `"`
            if c == "\"" && count1.isEmpty && register == nil {
                pendingPrefix = .register
                sequenceTokens.append(token)
                return
            }

            // Digits accumulate count1 (except leading "0" which is line-start motion)
            if c.isASCII && c.isNumber {
                if c != "0" || !count1.isEmpty {
                    count1.append(c)
                    sequenceTokens.append(token)
                    return
                }
            }

            // Core composable operators
            if let op = PendingOperator(rawValue: String(c)) {
                pendingOperator = op
                sequenceTokens.append(token)
                return
            }

            // Prefixes
            switch c {
            case "g":
                pendingPrefix = .gPrefix
                sequenceTokens.append(token)
                return
            case "z":
                pendingPrefix = .zPrefix
                sequenceTokens.append(token)
                return
            case "[":
                pendingPrefix = .bracketPrefix(open: true)
                sequenceTokens.append(token)
                return
            case "]":
                pendingPrefix = .bracketPrefix(open: false)
                sequenceTokens.append(token)
                return
            case "f", "F", "t", "T":
                if let kind = CharFindKind(rawValue: String(c)) {
                    pendingPrefix = .charFind(kind)
                    sequenceTokens.append(token)
                }
                return
            case "m":
                pendingPrefix = .markSet
                sequenceTokens.append(token)
                return
            case "'":
                pendingPrefix = .markJump(exact: false)
                sequenceTokens.append(token)
                return
            case "`":
                pendingPrefix = .markJump(exact: true)
                sequenceTokens.append(token)
                return
            case "r":
                pendingPrefix = .replaceChar
                sequenceTokens.append(token)
                return
            case "q":
                pendingPrefix = .macroRecord
                sequenceTokens.append(token)
                return
            case "@":
                pendingPrefix = .macroPlay
                sequenceTokens.append(token)
                return
            default:
                break
            }

            // Mode switches
            switch c {
            case "i":
                finishNormalCommand(token, summary: countPrefixLabel("光标前进入插入模式"), category: .modeSwitch, nextMode: .insert)
                return
            case "I":
                finishNormalCommand(token, summary: countPrefixLabel("行首非空字符前进入插入模式"), category: .modeSwitch, nextMode: .insert)
                return
            case "a":
                finishNormalCommand(token, summary: countPrefixLabel("光标后进入插入模式"), category: .modeSwitch, nextMode: .insert)
                return
            case "A":
                finishNormalCommand(token, summary: countPrefixLabel("行尾进入插入模式"), category: .modeSwitch, nextMode: .insert)
                return
            case "o":
                finishNormalCommand(token, summary: countPrefixLabel("下方新开一行并进入插入模式"), category: .modeSwitch, nextMode: .insert)
                return
            case "O":
                finishNormalCommand(token, summary: countPrefixLabel("上方新开一行并进入插入模式"), category: .modeSwitch, nextMode: .insert)
                return
            case "s":
                let n = effectiveCountNumber
                finishNormalCommand(token, summary: n > 1 ? "删除 \(n) 个字符并进入插入模式" : "删除当前字符并进入插入模式", category: .operatorEdit, nextMode: .insert)
                return
            case "S":
                let n = effectiveCountNumber
                finishNormalCommand(token, summary: n > 1 ? "清空 \(n) 行并进入插入模式" : "清空当前行并进入插入模式", category: .operatorEdit, nextMode: .insert)
                return
            case "C":
                finishNormalCommand(token, summary: "修改至行尾并进入插入模式", category: .operatorEdit, nextMode: .insert)
                return
            case "R":
                finishNormalCommand(token, summary: "进入连续覆盖替换模式", category: .modeSwitch, nextMode: .replace)
                return
            case "v":
                finishNormalCommand(token, summary: "进入字符可视选择模式", category: .modeSwitch, nextMode: .visual)
                return
            case "V":
                finishNormalCommand(token, summary: "进入行可视选择模式", category: .modeSwitch, nextMode: .visualLine)
                return
            case ":":
                clearPendingSequence()
                mode = .command
                commandLineText = ":"
                return
            case "/":
                clearPendingSequence()
                mode = .searchForward
                commandLineText = "/"
                return
            case "?":
                clearPendingSequence()
                mode = .searchBackward
                commandLineText = "?"
                return
            default:
                break
            }

            // Immediate Normal actions & single-key edits
            if let action = describeImmediateNormalAction(c, count: effectiveCountNumber, hasExplicitCount: !count1.isEmpty) {
                finishNormalCommand(token, summary: action.summary, category: action.category, nextMode: .normal)
                return
            }
        }

        // Ctrl shortcuts in Normal mode
        if case .ctrl(let c) = token {
            switch c {
            case "w":
                pendingPrefix = .ctrlW
                sequenceTokens.append(token)
                return
            case "v":
                finishNormalCommand(token, summary: "进入列块可视选择模式", category: .modeSwitch, nextMode: .visualBlock)
                return
            case "r":
                let n = effectiveCountNumber
                finishNormalCommand(token, summary: n > 1 ? "重做 \(n) 步修改" : "重做上一次撤销 (Redo)", category: .action, nextMode: .normal)
                return
            case "d":
                finishNormalCommand(token, summary: "向下滚动半屏", category: .motion, nextMode: .normal)
                return
            case "u":
                finishNormalCommand(token, summary: "向上滚动半屏", category: .motion, nextMode: .normal)
                return
            case "f":
                finishNormalCommand(token, summary: "向下翻一整页", category: .motion, nextMode: .normal)
                return
            case "b":
                finishNormalCommand(token, summary: "向上翻一整页", category: .motion, nextMode: .normal)
                return
            case "o":
                finishNormalCommand(token, summary: "跳回上一个历史光标位置", category: .motion, nextMode: .normal)
                return
            case "i":
                finishNormalCommand(token, summary: "前进到下一个历史光标位置", category: .motion, nextMode: .normal)
                return
            case "a":
                let n = effectiveCountNumber
                finishNormalCommand(token, summary: "将光标下数字增加 \(n)", category: .operatorEdit, nextMode: .normal)
                return
            case "x":
                let n = effectiveCountNumber
                finishNormalCommand(token, summary: "将光标下数字减少 \(n)", category: .operatorEdit, nextMode: .normal)
                return
            default:
                clearPendingSequence()
                return
            }
        }

        // Special keys (arrows, backspace, enter, space)
        if token == .backspace || token == .forwardDelete {
            let n = effectiveCountNumber
            let summary: String
            if token == .forwardDelete {
                summary = n > 1 ? "向右删除 \(n) 个字符" : "向右删除 1 个字符"
            } else {
                summary = n > 1 ? "光标向左移动 \(n) 格 (部分配置下向左删除)" : "光标向左移动 1 格"
            }
            finishNormalCommand(token, summary: summary, category: token == .forwardDelete ? .operatorEdit : .motion, nextMode: .normal)
            return
        }

        // Standard motions (arrows, hjkl, wbe, 0, $, ^, G, %, etc.)
        if let motionDesc = describeMotion(token, count: effectiveCountNumber, hasExplicitCount: !count1.isEmpty) {
            finishNormalCommand(token, summary: motionDesc, category: .motion, nextMode: .normal)
            return
        }

        // Unknown / unmatched key clears pending state gracefully
        clearPendingSequence()
    }

    private mutating func handleOperatorPending(_ op: PendingOperator, token: KeyToken) {
        // 1. Digits accumulate count2 (unless "0" with empty count2 -> motion to line start)
        if case .char(let c) = token, c.isASCII, c.isNumber {
            if c != "0" || !count2.isEmpty {
                count2.append(c)
                sequenceTokens.append(token)
                return
            }
        }

        // 2. Double operator acts on line(s), e.g. dd, 6dd, yy, 3yy, cc, >>, <<
        if case .char(let c) = token, let lineChar = op.doubleLineChar, c == lineChar {
            let n = effectiveCountNumber
            let summary = n > 1 ? "\(op.chineseVerb)从当前行起的 \(n) 行" : "\(op.chineseVerb)当前整行"
            finishNormalCommand(token, summary: summary, category: .operatorEdit, nextMode: op.entersInsertMode ? .insert : .normal)
            return
        }

        // 3. Text object modifier `i` / `a`
        if case .char(let c) = token, c == "i" || c == "a" {
            pendingPrefix = .textObject(inner: c == "i")
            sequenceTokens.append(token)
            return
        }

        // 4. Char find after operator (df, dt, cf, yt...)
        if case .char(let c) = token, let kind = CharFindKind(rawValue: String(c)) {
            pendingPrefix = .charFind(kind)
            sequenceTokens.append(token)
            return
        }

        // 5. g-prefix after operator (dgg, dge, yG...)
        if case .char(let c) = token, c == "g" {
            pendingPrefix = .gPrefix
            sequenceTokens.append(token)
            return
        }

        // 6. Motions complete the operator!
        if let motionDesc = describeMotionForOperator(token, op: op, count: effectiveCountNumber, hasExplicitCount: !count1.isEmpty || !count2.isEmpty) {
            finishNormalCommand(token, summary: motionDesc, category: .operatorEdit, nextMode: op.entersInsertMode ? .insert : .normal)
            return
        }

        // Otherwise cancel invalid sequence
        clearPendingSequence()
    }

    private mutating func handleNormalPendingPrefix(_ prefix: PendingPrefix, token: KeyToken) {
        switch prefix {
        case .register:
            if case .char(let c) = token {
                register = c
                pendingPrefix = nil
                sequenceTokens.append(token)
                return
            }
            clearPendingSequence()

        case .textObject(let inner):
            if case .char(let c) = token, let objDesc = describeTextObject(c, inner: inner) {
                let verb = pendingOperator?.chineseVerb ?? "操作"
                let nextMode: VimMode = (pendingOperator?.entersInsertMode == true) ? .insert : .normal
                finishNormalCommand(token, summary: "\(verb)\(objDesc)", category: .textObject, nextMode: nextMode)
                return
            }
            clearPendingSequence()

        case .charFind(let kind):
            if case .char(let c) = token {
                let n = effectiveCountNumber
                let nText = n > 1 ? "第 \(n) 个" : ""
                if let op = pendingOperator {
                    let nextMode: VimMode = op.entersInsertMode ? .insert : .normal
                    finishNormalCommand(token, summary: "\(op.chineseVerb)直到\(nText)字符「\(c)」", category: .operatorEdit, nextMode: nextMode)
                } else {
                    finishNormalCommand(token, summary: "\(kind.chineseDescription)\(nText)「\(c)」", category: .motion, nextMode: .normal)
                }
                return
            }
            clearPendingSequence()

        case .gPrefix:
            if case .char(let c) = token {
                if let op = pendingOperator {
                    let nextMode: VimMode = op.entersInsertMode ? .insert : .normal
                    switch c {
                    case "g":
                        let target = !count1.isEmpty ? "第 \(effectiveCountNumber) 行" : "文件首行"
                        finishNormalCommand(token, summary: "\(op.chineseVerb)至\(target)", category: .operatorEdit, nextMode: nextMode)
                        return
                    case "e":
                        finishNormalCommand(token, summary: "\(op.chineseVerb)至上一个词尾", category: .operatorEdit, nextMode: nextMode)
                        return
                    case "_":
                        finishNormalCommand(token, summary: "\(op.chineseVerb)至行尾非空字符", category: .operatorEdit, nextMode: nextMode)
                        return
                    default:
                        clearPendingSequence()
                        return
                    }
                } else {
                    // Case-transform operators `gu`, `gU`, `g~`
                    if c == "u" {
                        pendingPrefix = nil
                        pendingOperator = .lowercase
                        sequenceTokens.append(token)
                        return
                    }
                    if c == "U" {
                        pendingPrefix = nil
                        pendingOperator = .uppercase
                        sequenceTokens.append(token)
                        return
                    }
                    if c == "~" {
                        pendingPrefix = nil
                        pendingOperator = .toggleCase
                        sequenceTokens.append(token)
                        return
                    }
                    let summary: String
                    switch c {
                    case "g":
                        summary = !count1.isEmpty ? "跳转到第 \(effectiveCountNumber) 行" : "跳转到文件第一行"
                    case "e":
                        summary = "跳回上一个单词末尾"
                    case "d":
                        summary = "跳转到符号定义 (Go to Definition)"
                    case "j":
                        summary = "按自动折行向下移动一行"
                    case "k":
                        summary = "按自动折行向上移动一行"
                    case "v":
                        summary = "重新选中上一次的可视区域"
                    case "i":
                        summary = "回到上次插入位置并继续插入"
                    case "f":
                        summary = "打开光标路径对应的文件"
                    case "_":
                        summary = "跳到当前行最后一个非空字符"
                    case "J":
                        summary = "无缝合并下一行 (不插入空格)"
                    default:
                        clearPendingSequence()
                        return
                    }
                    let nextMode: VimMode = (c == "i") ? .insert : (c == "v" ? .visual : .normal)
                    finishNormalCommand(token, summary: summary, category: .motion, nextMode: nextMode)
                    return
                }
            }
            clearPendingSequence()

        case .zPrefix:
            if case .char(let c) = token {
                let summary: String?
                switch c {
                case "z": summary = "将当前行滚动到屏幕正中央"
                case "t": summary = "将当前行滚动到屏幕顶部"
                case "b": summary = "将当前行滚动到屏幕底部"
                case "a": summary = "切换光标处代码折叠开关"
                case "o": summary = "展开光标处代码折叠"
                case "c": summary = "折叠光标处代码块"
                case "R": summary = "展开文件中全部折叠"
                case "M": summary = "折叠文件中全部代码块"
                default: summary = nil
                }
                if let summary {
                    finishNormalCommand(token, summary: summary, category: .window, nextMode: .normal)
                    return
                }
            }
            clearPendingSequence()

        case .bracketPrefix(let isOpen):
            if case .char(let c) = token {
                let dir = isOpen ? "上一个" : "下一个"
                let summary: String?
                switch c {
                case "[" where isOpen: summary = "跳转到上一个函数 / 代码节开头"
                case "]" where !isOpen: summary = "跳转到下一个函数 / 代码节开头"
                case "c": summary = "跳转到\(dir) Git / Diff 变更块"
                case "d": summary = "跳转到\(dir)代码诊断 / 报错位置"
                case "b": summary = "切换到\(dir) Buffer 缓冲区"
                default: summary = nil
                }
                if let summary {
                    finishNormalCommand(token, summary: summary, category: .motion, nextMode: .normal)
                    return
                }
            }
            clearPendingSequence()

        case .markSet:
            if case .char(let c) = token {
                finishNormalCommand(token, summary: "设置位置书签「\(c)」", category: .action, nextMode: .normal)
                return
            }
            clearPendingSequence()

        case .markJump(let exact):
            if case .char(let c) = token {
                let loc = exact ? "精确行列" : "所在行首"
                finishNormalCommand(token, summary: "跳转到书签「\(c)」\(loc)", category: .motion, nextMode: .normal)
                return
            }
            clearPendingSequence()

        case .replaceChar:
            if case .char(let c) = token {
                let n = effectiveCountNumber
                let summary = n > 1 ? "将接下来的 \(n) 个字符替换为「\(c)」" : "将当前字符替换为「\(c)」"
                finishNormalCommand(token, summary: summary, category: .operatorEdit, nextMode: .normal)
                return
            }
            clearPendingSequence()

        case .macroRecord:
            if case .char(let c) = token {
                finishNormalCommand(token, summary: "开始录制宏到寄存器「\(c)」(再按 q 结束)", category: .action, nextMode: .normal)
                return
            }
            clearPendingSequence()

        case .macroPlay:
            if case .char(let c) = token {
                let n = effectiveCountNumber
                let summary = n > 1 ? "回放宏「\(c)」共 \(n) 次" : "回放宏「\(c)」"
                finishNormalCommand(token, summary: summary, category: .action, nextMode: .normal)
                return
            }
            clearPendingSequence()

        case .ctrlW:
            let summary: String?
            switch token {
            case .char("h"), .left: summary = "切换到左侧分屏窗口"
            case .char("j"), .down: summary = "切换到下方分屏窗口"
            case .char("k"), .up: summary = "切换到上方分屏窗口"
            case .char("l"), .right: summary = "切换到右侧分屏窗口"
            case .char("v"): summary = "垂直分屏 (左右并排)"
            case .char("s"): summary = "水平分屏 (上下排列)"
            case .char("q"), .char("c"): summary = "关闭当前分屏窗口"
            case .char("o"): summary = "仅保留当前窗口 (关闭其它分屏)"
            case .char("="): summary = "所有分屏恢复等宽等高"
            case .char("w"): summary = "轮换切换到下一个窗口"
            default: summary = nil
            }
            if let summary {
                finishNormalCommand(token, summary: summary, category: .window, nextMode: .normal)
            } else {
                clearPendingSequence()
            }
        }
    }

    private mutating func finishNormalCommand(_ token: KeyToken, summary: String, category: HintCategory, nextMode: VimMode) {
        let seq = (sequenceTokens + [token]).map(\.compactSequenceText).joined()
        recordCompletion(sequence: seq, summary: summary, category: category)
        mode = nextMode
        clearPendingSequence()
    }

    private mutating func recordCompletion(sequence: String, summary: String, category: HintCategory) {
        let item = CompletedCommand(sequence: sequence, summary: summary, category: category)
        lastCompleted = item
        recentHistory.insert(item, at: 0)
        if recentHistory.count > 6 {
            recentHistory.removeLast(recentHistory.count - 6)
        }
    }

    // MARK: - Helpers

    public var effectiveCountNumber: Int {
        let c1 = Int(count1) ?? 1
        let c2 = Int(count2) ?? 1
        return max(1, c1 * c2)
    }

    private func countPrefixLabel(_ base: String) -> String {
        if !count1.isEmpty {
            return "\(base)（完成后重复 \(effectiveCountNumber) 次）"
        }
        return base
    }

    private func describeImmediateNormalAction(_ c: Character, count n: Int, hasExplicitCount: Bool) -> (summary: String, category: HintCategory)? {
        switch c {
        case "x":
            return (hasExplicitCount ? "向右删除 \(n) 个字符" : "删除光标处字符", .operatorEdit)
        case "X":
            return (hasExplicitCount ? "向左删除 \(n) 个字符" : "删除光标前一个字符", .operatorEdit)
        case "D":
            return ("删除从光标到行尾的内容", .operatorEdit)
        case "Y":
            return (hasExplicitCount ? "复制从当前行起的 \(n) 行" : "复制当前整行", .operatorEdit)
        case "p":
            return (hasExplicitCount ? "在光标后粘贴 \(n) 次" : "在光标/当前行后粘贴", .action)
        case "P":
            return (hasExplicitCount ? "在光标前粘贴 \(n) 次" : "在光标/当前行前粘贴", .action)
        case "u":
            return (hasExplicitCount ? "撤销最近 \(n) 步修改" : "撤销上一步修改 (Undo)", .action)
        case ".":
            return (hasExplicitCount ? "重复上次编辑操作 \(n) 次" : "重复上一次编辑操作", .action)
        case "J":
            return (hasExplicitCount ? "合并接下来的 \(n) 行" : "将下一行合并到当前行末尾", .operatorEdit)
        case "~":
            return (hasExplicitCount ? "翻转接下来的 \(n) 个字符大小写" : "翻转当前字符大小写", .operatorEdit)
        case ";":
            return ("同方向重复上一次 f/t 字符查找", .motion)
        case ",":
            return ("反方向重复上一次 f/t 字符查找", .motion)
        case "n":
            return ("跳转到下一个搜索匹配项", .motion)
        case "N":
            return ("跳转到上一个搜索匹配项", .motion)
        case "*":
            return ("向下搜索光标下的完整单词", .motion)
        case "#":
            return ("向上搜索光标下的完整单词", .motion)
        default:
            return nil
        }
    }

    private func describeMotion(_ token: KeyToken, count n: Int, hasExplicitCount: Bool = false) -> String? {
        let times = hasExplicitCount ? " \(n) " : " 1 "
        switch token {
        case .left, .char("h"): return "向左移动\(times)格"
        case .down, .char("j"): return "向下移动\(times)行"
        case .up, .char("k"): return "向上移动\(times)行"
        case .right, .char("l"): return "向右移动\(times)格"
        case .space: return "向右移动\(times)格"
        case .enter: return "向下移动\(times)行并定位到行首非空字符"
        case .char("-"): return "向上移动\(times)行并定位到行首非空字符"
        case .char("+"): return "向下移动\(times)行并定位到行首非空字符"
        case .char("w"): return "向前移动\(hasExplicitCount ? " \(n) 个" : "到下一个")单词开头"
        case .char("W"): return "向前移动\(hasExplicitCount ? " \(n) 个" : "到下一个")空白分隔大词"
        case .char("b"): return "向后移动\(hasExplicitCount ? " \(n) 个" : "到上一个")单词开头"
        case .char("B"): return "向后移动\(hasExplicitCount ? " \(n) 个" : "到上一个")空白分隔大词"
        case .char("e"): return "向前跳到\(hasExplicitCount ? "第 \(n) 个" : "")单词末尾"
        case .char("E"): return "向前跳到\(hasExplicitCount ? "第 \(n) 个" : "")大词末尾"
        case .char("0"): return "跳转到当前行最开头 (第 0 列)"
        case .char("^"), .char("_"): return "跳转到当前行第一个非空字符"
        case .char("$"): return hasExplicitCount ? "跳到下方第 \(n) 行行尾" : "跳转到当前行行尾"
        case .char("G"): return hasExplicitCount ? "跳转到第 \(n) 行" : "跳转到文件最后一行"
        case .char("%"): return "跳转到匹配的成对括号 () [] {}"
        case .char("{"): return "向上跳转到\(hasExplicitCount ? "前 \(n) 个" : "上一个")段落空行"
        case .char("}"): return "向下跳转到\(hasExplicitCount ? "后 \(n) 个" : "下一个")段落空行"
        case .char("H"): return "移动到当前屏幕顶部 (High)"
        case .char("M"): return "移动到当前屏幕中部 (Middle)"
        case .char("L"): return "移动到当前屏幕底部 (Low)"
        default: return nil
        }
    }

    private func describeMotionForOperator(_ token: KeyToken, op: PendingOperator, count n: Int, hasExplicitCount: Bool) -> String? {
        let v = op.chineseVerb
        let nStr = hasExplicitCount ? "\(n) " : ""
        switch token {
        case .left, .char("h"): return "向左\(v)\(nStr)个字符"
        case .down, .char("j"): return "向下\(v)\(hasExplicitCount ? "\(n + 1)" : "2") 行 (含当前行)"
        case .up, .char("k"): return "向上\(v)\(hasExplicitCount ? "\(n + 1)" : "2") 行 (含当前行)"
        case .right, .char("l"): return "向右\(v)\(nStr)个字符"
        case .char("w"): return "\(v)接下来的 \(hasExplicitCount ? "\(n) 个" : "1 个")单词"
        case .char("W"): return "\(v)接下来的 \(hasExplicitCount ? "\(n) 个" : "1 个")空白分隔大词"
        case .char("e"): return "\(v)到\(hasExplicitCount ? "第 \(n) 个" : "")单词末尾"
        case .char("b"): return "向前\(v) \(hasExplicitCount ? "\(n) 个" : "1 个")单词"
        case .char("$"): return "\(v)到当前行尾"
        case .char("0"): return "\(v)到当前行首"
        case .char("^"): return "\(v)到行首第一个非空字符"
        case .char("%"): return "\(v)到匹配括号处"
        case .char("G"): return hasExplicitCount ? "\(v)至第 \(n) 行" : "\(v)到文件末尾"
        case .char("{"): return "\(v)到上一段开头"
        case .char("}"): return "\(v)到下一段末尾"
        case .enter: return "向下\(v)\(n + 1) 行"
        default: return nil
        }
    }

    private func describeTextObject(_ c: Character, inner: Bool) -> String? {
        let scope = inner ? "内部" : "及边界"
        switch c {
        case "w": return inner ? "光标所在单词 (不含空格)" : "光标所在单词 (含周围空格)"
        case "W": return inner ? "空白分隔大词内部" : "空白分隔大词及周围空格"
        case "s": return "当前句子\(scope)"
        case "p": return "当前段落\(scope)"
        case "\"": return "双引号 \"...\" \(scope)"
        case "'": return "单引号 '...' \(scope)"
        case "`": return "反引号 `...` \(scope)"
        case "(", ")", "b": return "小括号 (...) \(scope)"
        case "[", "]": return "中括号 [...] \(scope)"
        case "{", "}", "B": return "大括号 {...} \(scope)"
        case "<", ">": return "尖括号 <...> \(scope)"
        case "t": return "HTML / XML 标签 <tag>...</tag> \(scope)"
        default: return nil
        }
    }

    private func summarizeCommandLine(_ cmd: String) -> String {
        if cmd.hasPrefix("/") { return "向下搜索：\(cmd.dropFirst())" }
        if cmd.hasPrefix("?") { return "向上搜索：\(cmd.dropFirst())" }
        let body = cmd.dropFirst().trimmingCharacters(in: .whitespaces)
        switch body {
        case "w": return "保存当前文件"
        case "q": return "关闭当前窗口"
        case "q!": return "强制退出 (不保存修改)"
        case "wq", "x": return "保存并退出"
        case "wa": return "保存全部打开的文件"
        case "qa": return "退出全部窗口"
        case "noh", "nohlsearch": return "清除当前搜索高亮"
        case "vs", "vsplit": return "垂直分屏打开文件"
        case "sp", "split": return "水平分屏打开文件"
        case "bn", "bnext": return "切换到下一个 Buffer"
        case "bp", "bprev": return "切换到上一个 Buffer"
        default:
            if body.hasPrefix("%s/") || body.hasPrefix("s/") {
                return "执行正则查找替换"
            }
            if body.hasPrefix("set ") {
                return "修改编辑器选项：\(body)"
            }
            if Int(body) != nil {
                return "跳转到第 \(body) 行"
            }
            return "执行命令 \(cmd)"
        }
    }

    // MARK: - Snapshot & Dynamic Contextual Hint Generation

    public func makeSnapshot() -> GrammarSnapshot {
        let seqText = sequenceTokens.map(\.compactSequenceText).joined()

        switch mode {
        case .insert:
            return buildInsertSnapshot(seqText: seqText)
        case .replace:
            return buildReplaceSnapshot(seqText: seqText)
        case .command:
            return buildCommandSnapshot()
        case .searchForward, .searchBackward:
            return buildSearchSnapshot()
        case .visual, .visualLine, .visualBlock:
            return buildVisualSnapshot(seqText: seqText)
        case .normal:
            return buildNormalSnapshot(seqText: seqText)
        }
    }

    private func buildNormalSnapshot(seqText: String) -> GrammarSnapshot {
        // 1. Sub-prefix active states
        if let prefix = pendingPrefix {
            return buildNormalPrefixSnapshot(prefix: prefix, seqText: seqText)
        }

        // 2. Operator pending state (e.g. `d`, `6d`, `y`, `c`, `>`, `gu`)
        if let op = pendingOperator {
            return buildOperatorPendingSnapshot(op: op, seqText: seqText)
        }

        // 3. Count entered state (e.g. `6`, `12` — user's core example!)
        if !count1.isEmpty {
            return buildCountPendingSnapshot(seqText: seqText)
        }

        // 4. Register already selected (e.g. `"+`)
        if let reg = register {
            return buildRegisterSelectedSnapshot(reg: reg, seqText: seqText)
        }

        // 5. Holding Control modifier live in idle Normal mode -> reveal Ctrl shortcut layer!
        if heldModifiers.contains(.control) {
            return buildControlOverlaySnapshot()
        }

        // 6. Idle Normal mode (ready to compose)
        return buildNormalIdleSnapshot()
    }

    // MARK: - Snapshot Builders

    private func buildCountPendingSnapshot(seqText: String) -> GrammarSnapshot {
        let c = count1
        let n = effectiveCountNumber

        let slots: [FormulaSlot] = [
            FormulaSlot(id: "count", label: "计数", value: "×\(c)", status: .filled, category: .count),
            FormulaSlot(id: "op", label: "操作符 / 移动", value: "等待按键…", status: .active, category: .motion),
            FormulaSlot(id: "obj", label: "范围 / 对象", value: "可选", status: .empty, category: .textObject)
        ]

        let motionGroup = HintGroup(
            id: "count-motion",
            title: "方向与光标移动",
            subtitle: "直接重复移动 \(n) 次",
            sfSymbol: "arrow.up.and.down.and.arrow.left.and.right",
            category: .motion,
            hints: [
                KeyHint(
                    id: "c-arrows",
                    keyLabel: "← ↓ ↑ →",
                    title: "方向键移动 \(n) 格 / 行",
                    detail: "\(c)← 左移 · \(c)↓ 下移 · \(c)↑ 上移 · \(c)→ 右移",
                    category: .motion,
                    priority: 100,
                    triggerTokens: [.down],
                    physicalKeys: [.leftArrow, .downArrow, .upArrow, .rightArrow],
                    keycapMicroHint: "×\(c)"
                ),
                KeyHint(
                    id: "c-hjkl",
                    keyLabel: "h j k l",
                    title: "Vim 方向键移动 \(n) 次",
                    detail: "\(c)h 左 · \(c)j 下 \(n) 行 · \(c)k 上 \(n) 行 · \(c)l 右",
                    category: .motion,
                    priority: 96,
                    triggerTokens: [.char("j")],
                    physicalKeys: [.h, .j, .k, .l],
                    keycapMicroHint: "移\(c)"
                ),
                KeyHint(
                    id: "c-wbe",
                    keyLabel: "w / b / e",
                    title: "按单词移动 \(n) 个",
                    detail: "\(c)w 向前 \(n) 词 · \(c)b 向后 \(n) 词 · \(c)e 第 \(n) 词尾",
                    category: .motion,
                    priority: 92,
                    triggerTokens: [.char("w")],
                    physicalKeys: [.w, .b, .e],
                    keycapMicroHint: "词"
                ),
                KeyHint(
                    id: "c-G",
                    keyLabel: "G",
                    title: "跳转到第 \(n) 行",
                    detail: "\(c)G 直接定位到第 \(n) 行（或 \(c)f<字> 查找第 \(n) 个字符）",
                    category: .motion,
                    priority: 90,
                    triggerTokens: [.char("G")],
                    physicalKeys: [.g],
                    requiresShift: true,
                    keycapMicroHint: "跳\(c)行"
                )
            ]
        )

        let operatorGroup = HintGroup(
            id: "count-op",
            title: "删除与编辑操作",
            subtitle: "作用于 \(n) 个字符、词或行",
            sfSymbol: "scissors",
            category: .operatorEdit,
            hints: [
                KeyHint(
                    id: "c-d",
                    keyLabel: "d",
                    title: "删除操作符 (Delete)",
                    detail: "\(c)dd 删除 \(n) 行 · \(c)dw 删除 \(n) 词 · \(c)d↓ 向下删",
                    category: .operatorEdit,
                    priority: 99,
                    triggerTokens: [.char("d")],
                    physicalKeys: [.d],
                    keycapMicroHint: "删"
                ),
                KeyHint(
                    id: "c-x",
                    keyLabel: "x / ⌫",
                    title: "删除 \(n) 个字符",
                    detail: "\(c)x 向右删 \(n) 字 · \(c)X 向左删 \(n) 字 · \(c)s 删字并插入",
                    category: .operatorEdit,
                    priority: 95,
                    triggerTokens: [.char("x")],
                    physicalKeys: [.x, .delete, .s],
                    keycapMicroHint: "删字"
                ),
                KeyHint(
                    id: "c-cy",
                    keyLabel: "c / y",
                    title: "修改或复制 \(n) 行 / 词",
                    detail: "\(c)cc / \(c)cw 修改并插入 · \(c)yy / \(c)yw 复制 \(n) 行或词",
                    category: .operatorEdit,
                    priority: 91,
                    triggerTokens: [.char("c")],
                    physicalKeys: [.c, .y],
                    keycapMicroHint: "改/复"
                ),
                KeyHint(
                    id: "c-indent",
                    keyLabel: "> / <",
                    title: "缩进 \(n) 行",
                    detail: "\(c)>> 向右缩进 \(n) 行 · \(c)<< 向左缩进 \(n) 行",
                    category: .operatorEdit,
                    priority: 74,
                    triggerTokens: [.char(">")],
                    physicalKeys: [.period, .comma],
                    requiresShift: true,
                    keycapMicroHint: "缩进"
                )
            ]
        )

        let actionGroup = HintGroup(
            id: "count-action",
            title: "快捷动作与继续计数",
            subtitle: "重复执行或叠加位数",
            sfSymbol: "sparkles",
            category: .action,
            hints: [
                KeyHint(
                    id: "c-p",
                    keyLabel: "p / P",
                    title: "粘贴 \(n) 次",
                    detail: "\(c)p 光标后粘贴 \(n) 次 · \(c)P 光标前粘贴 \(n) 次",
                    category: .action,
                    priority: 85,
                    triggerTokens: [.char("p")],
                    physicalKeys: [.p],
                    keycapMicroHint: "贴"
                ),
                KeyHint(
                    id: "c-u",
                    keyLabel: "u / ⌃R",
                    title: "撤销 / 重做 \(n) 步",
                    detail: "\(c)u 连续撤销 \(n) 步 · \(c)⌃R 重做 \(n) 步",
                    category: .action,
                    priority: 80,
                    triggerTokens: [.char("u")],
                    physicalKeys: [.u],
                    keycapMicroHint: "撤"
                ),
                KeyHint(
                    id: "c-insert",
                    keyLabel: "i / a / o",
                    title: "重复插入 \(n) 次",
                    detail: "\(c)i / \(c)a / \(c)o 退出插入后将本次输入重复 \(n) 次",
                    category: .modeSwitch,
                    priority: 75,
                    triggerTokens: [.char("i")],
                    physicalKeys: [.i, .a, .o],
                    keycapMicroHint: "插"
                ),
                KeyHint(
                    id: "c-digits",
                    keyLabel: "0–9",
                    title: "继续输入多位数计数",
                    detail: "例如再按 0 变为 \(c)0 次",
                    category: .count,
                    priority: 65,
                    triggerTokens: [.char("0")],
                    physicalKeys: [.digit0, .digit1, .digit2, .digit3, .digit4, .digit5, .digit6, .digit7, .digit8, .digit9],
                    keycapMicroHint: "数"
                )
            ]
        )

        let groups = [motionGroup, operatorGroup, actionGroup]
        var highlights = buildHighlights(from: groups)
        // Also ensure g shows jump-line micro hint cleanly and Esc cancels
        highlights[.escape] = KeyboardKeyVisual(
            category: .prefix,
            microHint: "取消",
            isPrimary: false,
            hintTitle: "取消当前计数",
            hintDetail: "按 Esc 清空已输入的 \(c)"
        )
        // Highlight currently typed digits softly as part of count
        return GrammarSnapshot(
            mode: mode,
            sequenceTokens: sequenceTokens,
            sequenceText: seqText,
            phaseBadge: "计数 ×\(c)",
            headline: "已输入计数 \(c) · 按方向键移动或按 d / x / c / y 执行编辑",
            subheadline: "你可以直接按 ←↓↑→ / hjkl 移动 \(n) 次，或按 d / x / y 组合编辑命令",
            formulaSlots: slots,
            hintGroups: groups,
            keyHighlights: highlights,
            dimNonHighlightedKeys: true,
            heldModifiers: heldModifiers,
            lastCompleted: lastCompleted,
            recentHistory: recentHistory,
            commandLineText: commandLineText
        )
    }

    private func buildOperatorPendingSnapshot(op: PendingOperator, seqText: String) -> GrammarSnapshot {
        let prefixCount = effectiveCountNumber
        let hasCount = !count1.isEmpty || !count2.isEmpty
        let countLabel = hasCount ? "\(prefixCount)" : ""
        let verb = op.chineseVerb
        let fullPrefix = seqText

        let slots: [FormulaSlot] = [
            FormulaSlot(
                id: "count",
                label: "计数",
                value: hasCount ? "×\(prefixCount)" : "1",
                status: hasCount ? .filled : .empty,
                category: .count
            ),
            FormulaSlot(
                id: "op",
                label: "操作符",
                value: "\(op.rawValue) \(verb)",
                status: .filled,
                category: .operatorEdit
            ),
            FormulaSlot(
                id: "obj",
                label: "范围 / 文本对象",
                value: "等待按键…",
                status: .active,
                category: .motion
            )
        ]

        var groups: [HintGroup] = []

        if let lineKey = op.doubleLineChar, let linePhys = PhysicalKeyID.mapping(for: lineKey)?.key {
            let lineText = hasCount ? "\(fullPrefix)\(lineKey)：立即\(verb)从当前行起的 \(prefixCount) 行" : "\(op.lineActionExample)：立即\(verb)当前整行"
            groups.append(
                HintGroup(
                    id: "op-line",
                    title: "快捷整行\(verb)",
                    subtitle: "再按一次立即生效",
                    sfSymbol: "text.line.first.and.arrowtriangle.forward",
                    category: .operatorEdit,
                    hints: [
                        KeyHint(
                            id: "op-double",
                            keyLabel: String(lineKey),
                            title: hasCount ? "\(verb) \(prefixCount) 行" : "\(verb)当前整行",
                            detail: lineText,
                            category: .operatorEdit,
                            priority: 100,
                            triggerTokens: [.char(lineKey)],
                            physicalKeys: [linePhys],
                            requiresShift: lineKey.isUppercase || lineKey == ">" || lineKey == "<" || lineKey == "~",
                            keycapMicroHint: hasCount ? "\(prefixCount)行" : "整行"
                        )
                    ]
                )
            )
        }

        let motionGroup = HintGroup(
            id: "op-motion",
            title: "方向与移动范围",
            subtitle: "决定「\(verb)」覆盖的范围",
            sfSymbol: "arrow.left.and.right",
            category: .motion,
            hints: [
                KeyHint(
                    id: "op-arrows",
                    keyLabel: "← ↓ ↑ →",
                    title: "按方向键\(verb)",
                    detail: "\(fullPrefix)← / \(fullPrefix)↓ / \(fullPrefix)↑ / \(fullPrefix)→ 向指定方向\(verb)",
                    category: .motion,
                    priority: 96,
                    triggerTokens: [.down],
                    physicalKeys: [.leftArrow, .downArrow, .upArrow, .rightArrow],
                    keycapMicroHint: verb.prefix(1).description
                ),
                KeyHint(
                    id: "op-wbe",
                    keyLabel: "w / e / b",
                    title: "按单词\(verb)",
                    detail: "\(fullPrefix)w \(verb)\(hasCount ? "\(countLabel)个" : "")词 · \(fullPrefix)e 至词尾 · \(fullPrefix)b 向前\(verb)",
                    category: .motion,
                    priority: 94,
                    triggerTokens: [.char("w")],
                    physicalKeys: [.w, .e, .b],
                    keycapMicroHint: "词"
                ),
                KeyHint(
                    id: "op-hjkl",
                    keyLabel: "h j k l",
                    title: "按 Vim 方向\(verb)",
                    detail: "\(fullPrefix)h 左 · \(fullPrefix)j 下 · \(fullPrefix)k 上 · \(fullPrefix)l 右",
                    category: .motion,
                    priority: 90,
                    triggerTokens: [.char("j")],
                    physicalKeys: [.h, .j, .k, .l],
                    keycapMicroHint: "方向"
                ),
                KeyHint(
                    id: "op-line-ends",
                    keyLabel: "$ / 0 / ^",
                    title: "\(verb)到行尾 / 行首",
                    detail: "\(fullPrefix)$ 到行尾 · \(fullPrefix)0 到行首 · \(fullPrefix)^ 到首个非空字符",
                    category: .motion,
                    priority: 88,
                    triggerTokens: [.char("$")],
                    physicalKeys: [.digit4, .digit0, .digit6],
                    requiresShift: true,
                    keycapMicroHint: "行端"
                ),
                KeyHint(
                    id: "op-ft",
                    keyLabel: "f / t",
                    title: "\(verb)直到指定字符",
                    detail: "\(fullPrefix)f<字> 含目标字符 · \(fullPrefix)t<字> 不含目标字符",
                    category: .motion,
                    priority: 86,
                    triggerTokens: [.char("t")],
                    physicalKeys: [.f, .t],
                    keycapMicroHint: "找字"
                ),
                KeyHint(
                    id: "op-percent-G",
                    keyLabel: "% / G / gg",
                    title: "括号匹配与文件首尾",
                    detail: "\(fullPrefix)% 至匹配括号 · \(fullPrefix)G 至文末 · \(fullPrefix)gg 至文首",
                    category: .motion,
                    priority: 82,
                    triggerTokens: [.char("%")],
                    physicalKeys: [.digit5, .g],
                    keycapMicroHint: "跳转"
                )
            ]
        )

        let textObjectGroup = HintGroup(
            id: "op-textobj",
            title: "文本对象 (精准语义块)",
            subtitle: "无需光标停在开头",
            sfSymbol: "curlybraces",
            category: .textObject,
            hints: [
                KeyHint(
                    id: "op-inner",
                    keyLabel: "i",
                    title: "Inner 内部对象",
                    detail: "\(fullPrefix)iw 单词内 · \(fullPrefix)i\" 引号内 · \(fullPrefix)i( 括号内 · \(fullPrefix)i{ 块内",
                    category: .textObject,
                    priority: 98,
                    triggerTokens: [.char("i")],
                    physicalKeys: [.i],
                    keycapMicroHint: "内部"
                ),
                KeyHint(
                    id: "op-around",
                    keyLabel: "a",
                    title: "Around 含边界对象",
                    detail: "\(fullPrefix)aw 含空格词 · \(fullPrefix)a\" 含引号 · \(fullPrefix)a( 含括号 · \(fullPrefix)ap 整段",
                    category: .textObject,
                    priority: 97,
                    triggerTokens: [.char("a")],
                    physicalKeys: [.a],
                    keycapMicroHint: "含界"
                )
            ]
        )

        let count2Group = HintGroup(
            id: "op-count2",
            title: "叠加范围计数",
            subtitle: "例如 \(op.rawValue)2w 表示\(verb) 2 个词",
            sfSymbol: "number",
            category: .count,
            hints: [
                KeyHint(
                    id: "op-digits",
                    keyLabel: "1–9",
                    title: "指定作用次数",
                    detail: "输入数字后再接移动键（如 \(fullPrefix)3w / \(fullPrefix)5↓）",
                    category: .count,
                    priority: 64,
                    triggerTokens: [.char("2")],
                    physicalKeys: [.digit1, .digit2, .digit3, .digit7, .digit8, .digit9],
                    keycapMicroHint: "次"
                )
            ]
        )

        groups.append(contentsOf: [motionGroup, textObjectGroup, count2Group])

        var highlights = buildHighlights(from: groups)
        highlights[.escape] = KeyboardKeyVisual(
            category: .prefix,
            microHint: "取消",
            isPrimary: false,
            hintTitle: "取消\(verb)命令",
            hintDetail: "按 Esc 返回普通模式"
        )

        let sub = op.doubleLineChar != nil
            ? "按「\(op.doubleLineChar!)」立即整行\(verb)，按方向键/词键指定范围，或按 i / a 选择括号与引号对象"
            : "选择移动方向、词边界或按 i / a 指定文本对象"

        return GrammarSnapshot(
            mode: mode,
            sequenceTokens: sequenceTokens,
            sequenceText: seqText,
            phaseBadge: "等待范围 · \(verb)",
            headline: "正在组合「\(verb)」命令 · 请指定目标范围或文本对象",
            subheadline: sub,
            formulaSlots: slots,
            hintGroups: groups,
            keyHighlights: highlights,
            dimNonHighlightedKeys: true,
            heldModifiers: heldModifiers,
            lastCompleted: lastCompleted,
            recentHistory: recentHistory,
            commandLineText: commandLineText
        )
    }

    private func buildNormalPrefixSnapshot(prefix: PendingPrefix, seqText: String) -> GrammarSnapshot {
        switch prefix {
        case .textObject(let inner):
            let scopeName = inner ? "内部 (Inner)" : "含边界 (Around)"
            let verb = pendingOperator?.chineseVerb ?? "操作"
            let slots = [
                FormulaSlot(id: "op", label: "操作符", value: pendingOperator?.rawValue ?? "v", status: .filled, category: .operatorEdit),
                FormulaSlot(id: "mod", label: "范围", value: inner ? "i 内部" : "a 含边界", status: .filled, category: .textObject),
                FormulaSlot(id: "obj", label: "对象边界", value: "选择对象…", status: .active, category: .textObject)
            ]

            let wordGroup = HintGroup(
                id: "to-word",
                title: "词、句与段落",
                sfSymbol: "text.alignleft",
                category: .textObject,
                hints: [
                    KeyHint(id: "to-w", keyLabel: "w", title: "单词 (Word)", detail: "\(seqText)w \(verb)光标所在单词\(inner ? "" : "及周围空格")", category: .textObject, priority: 100, triggerTokens: [.char("w")], physicalKeys: [.w], keycapMicroHint: "词"),
                    KeyHint(id: "to-W", keyLabel: "W", title: "空白分隔大词", detail: "\(seqText)W 包含连字符/点号的完整 token", category: .textObject, priority: 85, triggerTokens: [.char("W")], physicalKeys: [.w], requiresShift: true, keycapMicroHint: "大词"),
                    KeyHint(id: "to-p", keyLabel: "p", title: "段落 (Paragraph)", detail: "\(seqText)p \(verb)整个连续段落", category: .textObject, priority: 95, triggerTokens: [.char("p")], physicalKeys: [.p], keycapMicroHint: "段"),
                    KeyHint(id: "to-s", keyLabel: "s", title: "句子 (Sentence)", detail: "\(seqText)s \(verb)当前句子", category: .textObject, priority: 82, triggerTokens: [.char("s")], physicalKeys: [.s], keycapMicroHint: "句")
                ]
            )

            let quoteGroup = HintGroup(
                id: "to-quote",
                title: "引号内容",
                sfSymbol: "quote.opening",
                category: .textObject,
                hints: [
                    KeyHint(id: "to-dq", keyLabel: "\"", title: "双引号 \"...\"", detail: "\(seqText)\" \(verb)双引号\(scopeName)", category: .textObject, priority: 98, triggerTokens: [.char("\"")], physicalKeys: [.quote], requiresShift: true, keycapMicroHint: "引号"),
                    KeyHint(id: "to-sq", keyLabel: "'", title: "单引号 '...'", detail: "\(seqText)' \(verb)单引号\(scopeName)", category: .textObject, priority: 96, triggerTokens: [.char("'")], physicalKeys: [.quote], keycapMicroHint: "单引"),
                    KeyHint(id: "to-bq", keyLabel: "`", title: "反引号 `...`", detail: "\(seqText)` \(verb)反引号代码片段\(scopeName)", category: .textObject, priority: 88, triggerTokens: [.char("`")], physicalKeys: [.grave], keycapMicroHint: "反引")
                ]
            )

            let bracketGroup = HintGroup(
                id: "to-bracket",
                title: "括号与标签块",
                sfSymbol: "curlybraces",
                category: .textObject,
                hints: [
                    KeyHint(id: "to-paren", keyLabel: "( ) / b", title: "小括号 (...)", detail: "\(seqText)( 或 \(seqText)b \(verb)小括号\(scopeName)", category: .textObject, priority: 97, triggerTokens: [.char("(")], physicalKeys: [.digit9, .digit0, .b], requiresShift: true, keycapMicroHint: "()"),
                    KeyHint(id: "to-brace", keyLabel: "{ } / B", title: "大括号 {...}", detail: "\(seqText){ 或 \(seqText)B \(verb)代码块\(scopeName)", category: .textObject, priority: 97, triggerTokens: [.char("{")], physicalKeys: [.leftBracket, .rightBracket], requiresShift: true, keycapMicroHint: "{}"),
                    KeyHint(id: "to-square", keyLabel: "[ ]", title: "中括号 [...]", detail: "\(seqText)[ \(verb)数组/索引中括号\(scopeName)", category: .textObject, priority: 92, triggerTokens: [.char("[")], physicalKeys: [.leftBracket, .rightBracket], keycapMicroHint: "[]"),
                    KeyHint(id: "to-angle", keyLabel: "< >", title: "尖括号 <...>", detail: "\(seqText)< \(verb)泛型或尖括号\(scopeName)", category: .textObject, priority: 86, triggerTokens: [.char("<")], physicalKeys: [.comma, .period], requiresShift: true, keycapMicroHint: "<>"),
                    KeyHint(id: "to-tag", keyLabel: "t", title: "HTML / XML 标签", detail: "\(seqText)t \(verb)成对标签\(scopeName)", category: .textObject, priority: 93, triggerTokens: [.char("t")], physicalKeys: [.t], keycapMicroHint: "标签")
                ]
            )

            let groups = [wordGroup, quoteGroup, bracketGroup]
            var highlights = buildHighlights(from: groups)
            highlights[.escape] = KeyboardKeyVisual(category: .prefix, microHint: "取消", isPrimary: false, hintTitle: "取消", hintDetail: "按 Esc 取消")
            return GrammarSnapshot(
                mode: mode,
                sequenceTokens: sequenceTokens,
                sequenceText: seqText,
                phaseBadge: "文本对象 · \(scopeName)",
                headline: "选择要「\(verb)」的文本对象边界",
                subheadline: inner ? "i 仅选中边界内部的内容，保留括号或引号本身" : "a 会连同外侧引号、括号或相邻空格一起操作",
                formulaSlots: slots,
                hintGroups: groups,
                keyHighlights: highlights,
                dimNonHighlightedKeys: true,
                heldModifiers: heldModifiers,
                lastCompleted: lastCompleted,
                recentHistory: recentHistory,
                commandLineText: commandLineText
            )

        case .charFind(let kind):
            let verb = pendingOperator?.chineseVerb ?? "跳转"
            let groups = [
                HintGroup(
                    id: "char-find",
                    title: "输入任意目标字符",
                    subtitle: "行内极速定位",
                    sfSymbol: "magnifyingglass",
                    category: .motion,
                    hints: [
                        KeyHint(id: "cf-any", keyLabel: "任意字符", title: "\(kind.chineseDescription)", detail: "按下当前行中任意字母、符号或括号即可\(verb)", category: .motion, priority: 100),
                        KeyHint(id: "cf-repeat", keyLabel: "; / ,", title: "查找后可快速重复", detail: "完成后按 ; 同方向继续查找，按 , 反方向查找", category: .action, priority: 80, physicalKeys: [.semicolon, .comma], keycapMicroHint: "重复")
                    ]
                )
            ]
            var highlights: [PhysicalKeyID: KeyboardKeyVisual] = [:]
            highlights[.escape] = KeyboardKeyVisual(category: .prefix, microHint: "取消", isPrimary: false, hintTitle: "取消字符查找", hintDetail: "按 Esc 取消")
            return GrammarSnapshot(
                mode: mode,
                sequenceTokens: sequenceTokens,
                sequenceText: seqText,
                phaseBadge: "行内字符查找 (\(kind.rawValue))",
                headline: "输入目标字符：\(kind.chineseDescription)",
                subheadline: "按下键盘上任意可见字符立即完成「\(seqText)<字符>」",
                formulaSlots: [
                    FormulaSlot(id: "find", label: "查找方式", value: kind.rawValue, status: .filled, category: .motion),
                    FormulaSlot(id: "target", label: "目标字符", value: "任意键…", status: .active, category: .action)
                ],
                hintGroups: groups,
                keyHighlights: highlights,
                dimNonHighlightedKeys: false,
                heldModifiers: heldModifiers,
                lastCompleted: lastCompleted,
                recentHistory: recentHistory,
                commandLineText: commandLineText
            )

        case .gPrefix:
            let gNav = HintGroup(
                id: "g-nav",
                title: "g 前缀跳转与定位",
                sfSymbol: "location.north.line",
                category: .motion,
                hints: [
                    KeyHint(id: "gg", keyLabel: "g", title: !count1.isEmpty ? "跳转到第 \(effectiveCountNumber) 行" : "跳到文件首行 (gg)", detail: !count1.isEmpty ? "\(count1)gg 直接跳至第 \(effectiveCountNumber) 行" : "gg 立即回到文档第一行", category: .motion, priority: 100, triggerTokens: [.char("g")], physicalKeys: [.g], keycapMicroHint: "首行"),
                    KeyHint(id: "gd", keyLabel: "d", title: "跳转到定义 (gd)", detail: "跳转到光标下变量/函数的声明位置", category: .motion, priority: 95, triggerTokens: [.char("d")], physicalKeys: [.d], keycapMicroHint: "定义"),
                    KeyHint(id: "ge", keyLabel: "e", title: "上一个词尾 (ge)", detail: "反向跳到前一个单词的末尾字符", category: .motion, priority: 88, triggerTokens: [.char("e")], physicalKeys: [.e], keycapMicroHint: "上词尾"),
                    KeyHint(id: "gjk", keyLabel: "j / k", title: "按视觉折行移动", detail: "gj / gk 在超长自动换行文本中逐视觉行移动", category: .motion, priority: 86, triggerTokens: [.char("j")], physicalKeys: [.j, .k], keycapMicroHint: "折行"),
                    KeyHint(id: "g_", keyLabel: "_", title: "行尾非空字符 (g_)", detail: "跳到本行最后一个非空白字符", category: .motion, priority: 82, triggerTokens: [.char("_")], physicalKeys: [.minus], requiresShift: true, keycapMicroHint: "非空尾"),
                    KeyHint(id: "gf", keyLabel: "f", title: "打开路径文件 (gf)", detail: "把光标下的文件路径作为文件打开", category: .motion, priority: 78, triggerTokens: [.char("f")], physicalKeys: [.f], keycapMicroHint: "打开")
                ]
            )
            let gEdit = HintGroup(
                id: "g-edit",
                title: "大小写转换与恢复",
                sfSymbol: "textformat.size",
                category: .operatorEdit,
                hints: [
                    KeyHint(id: "gu", keyLabel: "u / U / ~", title: "大小写转换操作符", detail: "guw 转小写 · gUw 转大写 · g~w 翻转大小写", category: .operatorEdit, priority: 94, triggerTokens: [.char("u")], physicalKeys: [.u, .grave], keycapMicroHint: "大小写"),
                    KeyHint(id: "gv", keyLabel: "v", title: "重选上次选区 (gv)", detail: "立即恢复上一次 Visual 模式的高亮选区", category: .modeSwitch, priority: 90, triggerTokens: [.char("v")], physicalKeys: [.v], keycapMicroHint: "重选"),
                    KeyHint(id: "gi", keyLabel: "i", title: "回到上次插入处 (gi)", detail: "跳回上次退出插入模式的位置并继续输入", category: .modeSwitch, priority: 85, triggerTokens: [.char("i")], physicalKeys: [.i], keycapMicroHint: "续插")
                ]
            )
            let groups = [gNav, gEdit]
            var highlights = buildHighlights(from: groups)
            highlights[.escape] = KeyboardKeyVisual(category: .prefix, microHint: "取消", isPrimary: false, hintTitle: "取消", hintDetail: "Esc 取消")
            return GrammarSnapshot(
                mode: mode,
                sequenceTokens: sequenceTokens,
                sequenceText: seqText,
                phaseBadge: "g 扩展前缀",
                headline: "g 扩展命令 · 跳转、大小写转换与选区恢复",
                subheadline: "最常用：gg 回到首行 · gd 跳转定义 · gu/gU 改大小写 · gv 重选上次区域",
                formulaSlots: [
                    FormulaSlot(id: "prefix", label: "前缀", value: "g", status: .filled, category: .prefix),
                    FormulaSlot(id: "sub", label: "子命令", value: "等待按键…", status: .active, category: .motion)
                ],
                hintGroups: groups,
                keyHighlights: highlights,
                dimNonHighlightedKeys: true,
                heldModifiers: heldModifiers,
                lastCompleted: lastCompleted,
                recentHistory: recentHistory,
                commandLineText: commandLineText
            )

        case .zPrefix:
            let zView = HintGroup(
                id: "z-view",
                title: "屏幕滚动定位",
                sfSymbol: "rectangle.center.inset.filled",
                category: .window,
                hints: [
                    KeyHint(id: "zz", keyLabel: "z", title: "当前行居中 (zz)", detail: "保持光标不变，将当前行滚到屏幕正中", category: .window, priority: 100, triggerTokens: [.char("z")], physicalKeys: [.z], keycapMicroHint: "居中"),
                    KeyHint(id: "zt", keyLabel: "t", title: "当前行置顶 (zt)", detail: "将当前行滚动到视口最顶部", category: .window, priority: 94, triggerTokens: [.char("t")], physicalKeys: [.t], keycapMicroHint: "置顶"),
                    KeyHint(id: "zb", keyLabel: "b", title: "当前行置底 (zb)", detail: "将当前行滚动到视口最底部", category: .window, priority: 92, triggerTokens: [.char("b")], physicalKeys: [.b], keycapMicroHint: "置底")
                ]
            )
            let zFold = HintGroup(
                id: "z-fold",
                title: "代码折叠管理",
                sfSymbol: "chevron.down.square",
                category: .prefix,
                hints: [
                    KeyHint(id: "za", keyLabel: "a", title: "切换折叠 (za)", detail: "展开或收起光标处代码块", category: .prefix, priority: 96, triggerTokens: [.char("a")], physicalKeys: [.a], keycapMicroHint: "切折"),
                    KeyHint(id: "zo", keyLabel: "o / c", title: "展开 / 关闭折叠", detail: "zo 展开当前折叠 · zc 关闭当前折叠", category: .prefix, priority: 90, triggerTokens: [.char("o")], physicalKeys: [.o, .c], keycapMicroHint: "折叠"),
                    KeyHint(id: "zRM", keyLabel: "R / M", title: "全部展开 / 全部折叠", detail: "zR 展开全文折叠 · zM 折叠全文代码块", category: .prefix, priority: 84, triggerTokens: [.char("R")], physicalKeys: [.r, .m], requiresShift: true, keycapMicroHint: "全折")
                ]
            )
            let groups = [zView, zFold]
            var highlights = buildHighlights(from: groups)
            highlights[.escape] = KeyboardKeyVisual(category: .prefix, microHint: "取消", isPrimary: false, hintTitle: "取消", hintDetail: "Esc 取消")
            return GrammarSnapshot(
                mode: mode,
                sequenceTokens: sequenceTokens,
                sequenceText: seqText,
                phaseBadge: "z 视图与折叠",
                headline: "z 命令 · 调整屏幕居中位置或控制代码折叠",
                subheadline: "推荐：zz 居中阅读 · zt 置顶 · za 一键切换折叠",
                formulaSlots: [
                    FormulaSlot(id: "prefix", label: "前缀", value: "z", status: .filled, category: .window),
                    FormulaSlot(id: "sub", label: "操作", value: "等待按键…", status: .active, category: .window)
                ],
                hintGroups: groups,
                keyHighlights: highlights,
                dimNonHighlightedKeys: true,
                heldModifiers: heldModifiers,
                lastCompleted: lastCompleted,
                recentHistory: recentHistory,
                commandLineText: commandLineText
            )

        case .register:
            let regGroup = HintGroup(
                id: "reg-select",
                title: "选择剪贴板 / 寄存器",
                subtitle: "选定后继续输入 y / d / p",
                sfSymbol: "doc.on.clipboard",
                category: .prefix,
                hints: [
                    KeyHint(id: "reg-plus", keyLabel: "+ / *", title: "macOS 系统剪贴板", detail: "\"+y 复制到系统剪贴板 · \"+p 从系统剪贴板粘贴", category: .action, priority: 100, triggerTokens: [.char("+")], physicalKeys: [.equal, .digit8], requiresShift: true, keycapMicroHint: "剪贴板"),
                    KeyHint(id: "reg-blackhole", keyLabel: "_", title: "黑洞寄存器 (不覆盖剪贴板)", detail: "\"_dd 删除整行且不污染默认粘贴内容", category: .operatorEdit, priority: 98, triggerTokens: [.char("_")], physicalKeys: [.minus], requiresShift: true, keycapMicroHint: "黑洞"),
                    KeyHint(id: "reg-zero", keyLabel: "0", title: "最近一次复制内容", detail: "\"0p 始终粘贴最近 yank 的内容 (不受 delete 影响)", category: .action, priority: 94, triggerTokens: [.char("0")], physicalKeys: [.digit0], keycapMicroHint: "近复"),
                    KeyHint(id: "reg-az", keyLabel: "a–z", title: "命名寄存器", detail: "存入专属槽位，如 \"ayy 复制到 a，\"ap 粘贴 a", category: .prefix, priority: 80, triggerTokens: [.char("a")], physicalKeys: [.a, .b, .c], keycapMicroHint: "槽位")
                ]
            )
            let groups = [regGroup]
            var highlights = buildHighlights(from: groups)
            highlights[.escape] = KeyboardKeyVisual(category: .prefix, microHint: "取消", isPrimary: false, hintTitle: "取消", hintDetail: "Esc 取消")
            return GrammarSnapshot(
                mode: mode,
                sequenceTokens: sequenceTokens,
                sequenceText: seqText,
                phaseBadge: "选择寄存器",
                headline: "指定目标寄存器 · 配合复制、删除或粘贴使用",
                subheadline: "最实用：\"+y 复制到系统剪贴板 · \"_d 无痕删除不覆盖粘贴板",
                formulaSlots: [
                    FormulaSlot(id: "reg", label: "寄存器", value: "\" + ?", status: .active, category: .prefix),
                    FormulaSlot(id: "op", label: "后续操作", value: "y / d / p", status: .empty, category: .operatorEdit)
                ],
                hintGroups: groups,
                keyHighlights: highlights,
                dimNonHighlightedKeys: true,
                heldModifiers: heldModifiers,
                lastCompleted: lastCompleted,
                recentHistory: recentHistory,
                commandLineText: commandLineText
            )

        case .ctrlW:
            let wMove = HintGroup(
                id: "cw-move",
                title: "切换分屏焦点",
                sfSymbol: "rectangle.split.2x2",
                category: .window,
                hints: [
                    KeyHint(id: "cw-hjkl", keyLabel: "h j k l", title: "切换到对应方向分屏", detail: "⌃W h 左 · ⌃W j 下 · ⌃W k 上 · ⌃W l 右", category: .window, priority: 100, triggerTokens: [.char("l")], physicalKeys: [.h, .j, .k, .l, .leftArrow, .downArrow, .upArrow, .rightArrow], keycapMicroHint: "切屏"),
                    KeyHint(id: "cw-w", keyLabel: "w", title: "轮换到下一个窗口", detail: "依次循环切换所有已打开窗口", category: .window, priority: 88, triggerTokens: [.char("w")], physicalKeys: [.w], keycapMicroHint: "轮换")
                ]
            )
            let wManage = HintGroup(
                id: "cw-manage",
                title: "创建与管理分屏",
                sfSymbol: "macwindow.badge.plus",
                category: .action,
                hints: [
                    KeyHint(id: "cw-v", keyLabel: "v", title: "垂直分屏 (左右)", detail: "⌃W v 创建左右并排窗口", category: .action, priority: 98, triggerTokens: [.char("v")], physicalKeys: [.v], keycapMicroHint: "竖分"),
                    KeyHint(id: "cw-s", keyLabel: "s", title: "水平分屏 (上下)", detail: "⌃W s 创建上下分屏窗口", category: .action, priority: 96, triggerTokens: [.char("s")], physicalKeys: [.s], keycapMicroHint: "横分"),
                    KeyHint(id: "cw-q", keyLabel: "q / c", title: "关闭当前分屏", detail: "关闭当前聚焦的窗口", category: .operatorEdit, priority: 92, triggerTokens: [.char("q")], physicalKeys: [.q, .c], keycapMicroHint: "关闭"),
                    KeyHint(id: "cw-o", keyLabel: "o", title: "仅保留当前窗口", detail: "关闭其他所有分屏，独占视口", category: .action, priority: 86, triggerTokens: [.char("o")], physicalKeys: [.o], keycapMicroHint: "独占"),
                    KeyHint(id: "cw-eq", keyLabel: "=", title: "平均分配窗口尺寸", detail: "所有分屏恢复等宽等高", category: .window, priority: 82, triggerTokens: [.char("=")], physicalKeys: [.equal], keycapMicroHint: "等宽")
                ]
            )
            let groups = [wMove, wManage]
            var highlights = buildHighlights(from: groups)
            highlights[.escape] = KeyboardKeyVisual(category: .prefix, microHint: "取消", isPrimary: false, hintTitle: "取消", hintDetail: "Esc 取消")
            return GrammarSnapshot(
                mode: mode,
                sequenceTokens: sequenceTokens,
                sequenceText: seqText,
                phaseBadge: "⌃W 窗口管理",
                headline: "窗口分屏命令 · 切换、新建或关闭窗口",
                subheadline: "按 h/j/k/l 切焦点，按 v / s 新建分屏，按 q 关闭当前窗口",
                formulaSlots: [
                    FormulaSlot(id: "cw", label: "窗口前缀", value: "⌃W", status: .filled, category: .window),
                    FormulaSlot(id: "act", label: "动作", value: "等待按键…", status: .active, category: .window)
                ],
                hintGroups: groups,
                keyHighlights: highlights,
                dimNonHighlightedKeys: true,
                heldModifiers: heldModifiers,
                lastCompleted: lastCompleted,
                recentHistory: recentHistory,
                commandLineText: commandLineText
            )

        case .bracketPrefix(let isOpen):
            let dir = isOpen ? "上一个" : "下一个"
            let keyChar = isOpen ? "[" : "]"
            let group = HintGroup(
                id: "br-nav",
                title: "跳转到\(dir)结构节点",
                sfSymbol: isOpen ? "chevron.backward.2" : "chevron.forward.2",
                category: .motion,
                hints: [
                    KeyHint(id: "br-same", keyLabel: keyChar, title: "\(dir)函数 / 节开头", detail: "\(keyChar)\(keyChar) 在代码块与函数间快速跳跃", category: .motion, priority: 100, triggerTokens: [.char(Character(keyChar))], physicalKeys: [isOpen ? .leftBracket : .rightBracket], keycapMicroHint: "函数"),
                    KeyHint(id: "br-c", keyLabel: "c", title: "\(dir) Git / Diff 变更", detail: "\(keyChar)c 在代码修改块间跳转", category: .motion, priority: 95, triggerTokens: [.char("c")], physicalKeys: [.c], keycapMicroHint: "变更"),
                    KeyHint(id: "br-d", keyLabel: "d", title: "\(dir)报错 / 诊断", detail: "\(keyChar)d 在 LSP 诊断问题间跳转", category: .operatorEdit, priority: 92, triggerTokens: [.char("d")], physicalKeys: [.d], keycapMicroHint: "报错"),
                    KeyHint(id: "br-b", keyLabel: "b", title: "\(dir) Buffer 缓冲区", detail: "\(keyChar)b 切换已打开文件缓冲", category: .window, priority: 84, triggerTokens: [.char("b")], physicalKeys: [.b], keycapMicroHint: "文件")
                ]
            )
            let groups = [group]
            var highlights = buildHighlights(from: groups)
            highlights[.escape] = KeyboardKeyVisual(category: .prefix, microHint: "取消", isPrimary: false, hintTitle: "取消", hintDetail: "Esc 取消")
            return GrammarSnapshot(
                mode: mode,
                sequenceTokens: sequenceTokens,
                sequenceText: seqText,
                phaseBadge: "\(keyChar) 导航前缀",
                headline: "选择要跳转到\(dir)代码结构",
                subheadline: "常见于 Neovim / Vim 代码导航：函数、Diff 变更、LSP 诊断",
                formulaSlots: [
                    FormulaSlot(id: "dir", label: "方向", value: "\(keyChar) \(dir)", status: .filled, category: .motion),
                    FormulaSlot(id: "target", label: "目标", value: "等待按键…", status: .active, category: .motion)
                ],
                hintGroups: groups,
                keyHighlights: highlights,
                dimNonHighlightedKeys: true,
                heldModifiers: heldModifiers,
                lastCompleted: lastCompleted,
                recentHistory: recentHistory,
                commandLineText: commandLineText
            )

        case .markSet, .markJump:
            let isSet = (prefix == .markSet)
            let group = HintGroup(
                id: "mark-group",
                title: isSet ? "输入书签名称 (a–z / A–Z)" : "选择要跳转的书签",
                sfSymbol: "bookmark",
                category: .prefix,
                hints: [
                    KeyHint(id: "mk-local", keyLabel: "a–z", title: "当前文件局部书签", detail: isSet ? "例如 ma 在此处打上书签 a" : "例如 'a 跳回书签 a 所在行", category: .prefix, priority: 100, triggerTokens: [.char("a")], physicalKeys: [.a, .m, .k], keycapMicroHint: "书签"),
                    KeyHint(id: "mk-global", keyLabel: "A–Z", title: "跨文件全局书签", detail: "在多个文件之间随时一键跳回", category: .action, priority: 90, physicalKeys: [.a], requiresShift: true, keycapMicroHint: "全局"),
                    KeyHint(id: "mk-last", keyLabel: "' / .", title: "上次位置 / 上次修改处", detail: "'' 返回跳转前位置 · '. 跳到上次编辑位置", category: .motion, priority: 88, triggerTokens: [.char("'")], physicalKeys: [.quote, .period], keycapMicroHint: "上次")
                ]
            )
            return GrammarSnapshot(
                mode: mode,
                sequenceTokens: sequenceTokens,
                sequenceText: seqText,
                phaseBadge: isSet ? "设置书签" : "跳转书签",
                headline: isSet ? "按任意字母键保存当前位置为书签" : "按对应字母键跳转到书签位置",
                subheadline: "小写 a–z 为文件内书签，大写 A–Z 为全局跨文件书签",
                formulaSlots: [
                    FormulaSlot(id: "mk", label: "书签动作", value: seqText, status: .filled, category: .prefix),
                    FormulaSlot(id: "id", label: "书签名", value: "a–z / A–Z", status: .active, category: .action)
                ],
                hintGroups: [group],
                keyHighlights: buildHighlights(from: [group]),
                dimNonHighlightedKeys: false,
                heldModifiers: heldModifiers,
                lastCompleted: lastCompleted,
                recentHistory: recentHistory,
                commandLineText: commandLineText
            )

        case .replaceChar:
            let n = effectiveCountNumber
            let group = HintGroup(
                id: "r-char",
                title: "单字符原地替换",
                sfSymbol: "character.cursor.ibeam",
                category: .operatorEdit,
                hints: [
                    KeyHint(id: "r-any", keyLabel: "任意字符", title: n > 1 ? "替换为目标字符 (×\(n))" : "替换光标处的单个字符", detail: "按下后立即替换并保持在 Normal 模式，无需按 Esc", category: .operatorEdit, priority: 100)
                ]
            )
            return GrammarSnapshot(
                mode: mode,
                sequenceTokens: sequenceTokens,
                sequenceText: seqText,
                phaseBadge: "单字替换 (r)",
                headline: "输入替换字符 · 替换后自动留在 Normal 模式",
                subheadline: "按任意字符覆盖当前字符，或按 Esc 取消",
                formulaSlots: [
                    FormulaSlot(id: "r", label: "命令", value: "r 替换", status: .filled, category: .operatorEdit),
                    FormulaSlot(id: "ch", label: "新字符", value: "任意键…", status: .active, category: .action)
                ],
                hintGroups: [group],
                keyHighlights: [.escape: KeyboardKeyVisual(category: .prefix, microHint: "取消", isPrimary: false, hintTitle: "取消", hintDetail: "Esc 取消")],
                dimNonHighlightedKeys: false,
                heldModifiers: heldModifiers,
                lastCompleted: lastCompleted,
                recentHistory: recentHistory,
                commandLineText: commandLineText
            )

        case .macroRecord, .macroPlay:
            let isRec = (prefix == .macroRecord)
            let group = HintGroup(
                id: "macro",
                title: isRec ? "录制宏到寄存器" : "回放已录制的宏",
                sfSymbol: "record.circle",
                category: .action,
                hints: [
                    KeyHint(id: "mac-az", keyLabel: "a–z", title: isRec ? "选择宏槽位开始录制" : "执行对应寄存器中的宏", detail: isRec ? "如 qa 开始录，操作完毕后再按 q 停止" : "如 @a 执行一次，6@a 执行 6 次，@@ 重复上次", category: .action, priority: 100, triggerTokens: [.char("a")], physicalKeys: [.a, .q], keycapMicroHint: "宏")
                ]
            )
            return GrammarSnapshot(
                mode: mode,
                sequenceTokens: sequenceTokens,
                sequenceText: seqText,
                phaseBadge: isRec ? "录制宏 (q)" : "回放宏 (@)",
                headline: isRec ? "按 a–z 选择寄存器开始录制宏" : "按 a–z 回放宏（或再按 @ 重复上次）",
                subheadline: "宏非常适合对多行数据批量重复同一套编辑步骤",
                formulaSlots: [
                    FormulaSlot(id: "mac", label: "宏", value: seqText, status: .filled, category: .action),
                    FormulaSlot(id: "reg", label: "寄存器", value: "a–z", status: .active, category: .prefix)
                ],
                hintGroups: [group],
                keyHighlights: buildHighlights(from: [group]),
                dimNonHighlightedKeys: false,
                heldModifiers: heldModifiers,
                lastCompleted: lastCompleted,
                recentHistory: recentHistory,
                commandLineText: commandLineText
            )
        }
    }

    private func buildRegisterSelectedSnapshot(reg: Character, seqText: String) -> GrammarSnapshot {
        let regName = (reg == "+" || reg == "*") ? "系统剪贴板" : (reg == "_" ? "黑洞寄存器" : "寄存器「\(reg)」")
        let group = HintGroup(
            id: "reg-next",
            title: "配合 \(regName) 执行操作",
            sfSymbol: "doc.on.clipboard.fill",
            category: .operatorEdit,
            hints: [
                KeyHint(id: "rn-y", keyLabel: "y", title: "复制到\(regName)", detail: "\(seqText)yy 复制整行 · \(seqText)yw 复制单词", category: .operatorEdit, priority: 100, triggerTokens: [.char("y")], physicalKeys: [.y], keycapMicroHint: "复"),
                KeyHint(id: "rn-p", keyLabel: "p / P", title: "从\(regName)粘贴", detail: "\(seqText)p 光标后粘贴 · \(seqText)P 光标前粘贴", category: .action, priority: 98, triggerTokens: [.char("p")], physicalKeys: [.p], keycapMicroHint: "贴"),
                KeyHint(id: "rn-d", keyLabel: "d", title: "删除并存入\(regName)", detail: "\(seqText)dd 删除整行 · \(seqText)dw 删除单词", category: .operatorEdit, priority: 94, triggerTokens: [.char("d")], physicalKeys: [.d], keycapMicroHint: "删"),
                KeyHint(id: "rn-c", keyLabel: "c", title: "修改并存入\(regName)", detail: "\(seqText)cw 修改单词并进入插入", category: .operatorEdit, priority: 88, triggerTokens: [.char("c")], physicalKeys: [.c], keycapMicroHint: "改")
            ]
        )
        let groups = [group]
        var highlights = buildHighlights(from: groups)
        highlights[.escape] = KeyboardKeyVisual(category: .prefix, microHint: "取消", isPrimary: false, hintTitle: "取消", hintDetail: "Esc 取消")
        return GrammarSnapshot(
            mode: mode,
            sequenceTokens: sequenceTokens,
            sequenceText: seqText,
            phaseBadge: "已选 \(regName)",
            headline: "已选定 \(regName) · 请按 y / p / d / c 完成操作",
            subheadline: "也可以先输入数字计数再按操作符，如 \(seqText)3yy",
            formulaSlots: [
                FormulaSlot(id: "reg", label: "寄存器", value: seqText, status: .filled, category: .prefix),
                FormulaSlot(id: "op", label: "操作", value: "y / p / d / c", status: .active, category: .operatorEdit)
            ],
            hintGroups: groups,
            keyHighlights: highlights,
            dimNonHighlightedKeys: true,
            heldModifiers: heldModifiers,
            lastCompleted: lastCompleted,
            recentHistory: recentHistory,
            commandLineText: commandLineText
        )
    }

    private func buildControlOverlaySnapshot() -> GrammarSnapshot {
        let scrollGroup = HintGroup(
            id: "ctrl-scroll",
            title: "翻页与跳转历史",
            sfSymbol: "scroll",
            category: .motion,
            hints: [
                KeyHint(id: "ct-du", keyLabel: "⌃D / ⌃U", title: "向下 / 向上翻半页", detail: "阅读长代码最顺手的半屏滚动", category: .motion, priority: 100, triggerTokens: [.ctrl("d")], physicalKeys: [.d, .u], requiresControl: true, keycapMicroHint: "半页"),
                KeyHint(id: "ct-fb", keyLabel: "⌃F / ⌃B", title: "向下 / 向上翻整页", detail: "Forward / Backward 整屏翻页", category: .motion, priority: 90, triggerTokens: [.ctrl("f")], physicalKeys: [.f, .b], requiresControl: true, keycapMicroHint: "整页"),
                KeyHint(id: "ct-oi", keyLabel: "⌃O / ⌃I", title: "跳转历史后退 / 前进", detail: "像浏览器一样在代码跳转点间往返", category: .motion, priority: 96, triggerTokens: [.ctrl("o")], physicalKeys: [.o, .i], requiresControl: true, keycapMicroHint: "历史")
            ]
        )
        let editGroup = HintGroup(
            id: "ctrl-edit",
            title: "重做、窗口与列块选择",
            sfSymbol: "command",
            category: .action,
            hints: [
                KeyHint(id: "ct-r", keyLabel: "⌃R", title: "重做 (Redo)", detail: "恢复被 u 撤销的修改", category: .action, priority: 99, triggerTokens: [.ctrl("r")], physicalKeys: [.r], requiresControl: true, keycapMicroHint: "重做"),
                KeyHint(id: "ct-w", keyLabel: "⌃W", title: "窗口分屏前缀", detail: "⌃W h/j/k/l 切屏 · ⌃W v 竖分 · ⌃W q 关闭", category: .window, priority: 98, triggerTokens: [.ctrl("w")], physicalKeys: [.w], requiresControl: true, keycapMicroHint: "窗口"),
                KeyHint(id: "ct-v", keyLabel: "⌃V", title: "列块可视模式", detail: "按矩形列选中多行批量编辑", category: .modeSwitch, priority: 95, triggerTokens: [.ctrl("v")], physicalKeys: [.v], requiresControl: true, keycapMicroHint: "块选"),
                KeyHint(id: "ct-ax", keyLabel: "⌃A / ⌃X", title: "数字加 1 / 减 1", detail: "快速递增或递减光标下的数字", category: .operatorEdit, priority: 86, triggerTokens: [.ctrl("a")], physicalKeys: [.a, .x], requiresControl: true, keycapMicroHint: "±1"),
                KeyHint(id: "ct-esc", keyLabel: "⌃[", title: "等效 Esc 键", detail: "手不离主键盘区快速返回 Normal", category: .modeSwitch, priority: 82, triggerTokens: [.ctrl("[")], physicalKeys: [.leftBracket], requiresControl: true, keycapMicroHint: "Esc")
            ]
        )
        let groups = [scrollGroup, editGroup]
        return GrammarSnapshot(
            mode: mode,
            sequenceTokens: sequenceTokens,
            sequenceText: "⌃",
            phaseBadge: "按住 Control",
            headline: "Control 组合快捷键层 · 翻页、重做与分屏控制",
            subheadline: "松开 ⌃ Control 键即回到常规 Normal 语法提示",
            formulaSlots: [
                FormulaSlot(id: "ctrl", label: "修饰键", value: "⌃ Control", status: .filled, category: .window),
                FormulaSlot(id: "key", label: "组合键", value: "D / U / R / W / V…", status: .active, category: .action)
            ],
            hintGroups: groups,
            keyHighlights: buildHighlights(from: groups),
            dimNonHighlightedKeys: true,
            heldModifiers: heldModifiers,
            lastCompleted: lastCompleted,
            recentHistory: recentHistory,
            commandLineText: commandLineText
        )
    }

    private func buildNormalIdleSnapshot() -> GrammarSnapshot {
        let countAndOp = HintGroup(
            id: "idle-compose",
            title: "动词 + 计数：开始组合语法",
            subtitle: "例如输入 6 → ↓ / d / G，或输入 d → i → w",
            sfSymbol: "wand.and.stars",
            category: .operatorEdit,
            hints: [
                KeyHint(id: "id-num", keyLabel: "1–9", title: "输入重复计数 (如 6)", detail: "输入数字后自动提示关联的方向键、删除键与跳转", category: .count, priority: 95, triggerTokens: [.char("6")], physicalKeys: [.digit1, .digit2, .digit3, .digit4, .digit5, .digit6, .digit7, .digit8, .digit9], keycapMicroHint: "次数"),
                KeyHint(id: "id-d", keyLabel: "d", title: "删除操作符 (Delete)", detail: "dd 删行 · dw 删词 · di\" 删引号内 · d↓ 向下删", category: .operatorEdit, priority: 99, triggerTokens: [.char("d")], physicalKeys: [.d], keycapMicroHint: "删"),
                KeyHint(id: "id-c", keyLabel: "c", title: "修改操作符 (Change)", detail: "cc 改行 · cw 改词 · ci( 改括号内并插入", category: .operatorEdit, priority: 96, triggerTokens: [.char("c")], physicalKeys: [.c], keycapMicroHint: "改"),
                KeyHint(id: "id-y", keyLabel: "y", title: "复制操作符 (Yank)", detail: "yy 复制整行 · yw 复制词 · yi{ 复制代码块", category: .operatorEdit, priority: 94, triggerTokens: [.char("y")], physicalKeys: [.y], keycapMicroHint: "复"),
                KeyHint(id: "id-xup", keyLabel: "x / u / p / .", title: "高频单键编辑", detail: "x 删字 · u 撤销 · p 粘贴 · . 重复上次编辑", category: .action, priority: 88, triggerTokens: [.char("u")], physicalKeys: [.x, .u, .p, .period], keycapMicroHint: "编辑")
            ]
        )

        let motionGroup = HintGroup(
            id: "idle-motion",
            title: "高频移动与跳转",
            sfSymbol: "arrow.up.and.down.and.arrow.left.and.right",
            category: .motion,
            hints: [
                KeyHint(id: "id-hjkl", keyLabel: "h j k l / ←↓↑→", title: "基础方向移动", detail: "左 / 下 / 上 / 右移动，配合前置数字加速", category: .motion, priority: 92, triggerTokens: [.char("j")], physicalKeys: [.h, .j, .k, .l, .leftArrow, .downArrow, .upArrow, .rightArrow], keycapMicroHint: "移动"),
                KeyHint(id: "id-wbe", keyLabel: "w / b / e", title: "按单词跳跃", detail: "w 下个词首 · b 上个词首 · e 当前词尾", category: .motion, priority: 90, triggerTokens: [.char("w")], physicalKeys: [.w, .b, .e], keycapMicroHint: "词"),
                KeyHint(id: "id-line", keyLabel: "0 / ^ / $", title: "行首与行尾", detail: "0 绝对行首 · ^ 首个非空字符 · $ 行尾", category: .motion, priority: 84, triggerTokens: [.char("$")], physicalKeys: [.digit0], keycapMicroHint: "行首"),
                KeyHint(id: "id-ft", keyLabel: "f / t", title: "行内字符定位", detail: "f<字> 跳到字符上 · t<字> 跳到字符前", category: .motion, priority: 86, triggerTokens: [.char("f")], physicalKeys: [.f, .t], keycapMicroHint: "找字")
            ]
        )

        let modeAndPrefix = HintGroup(
            id: "idle-mode",
            title: "模式切换与高级前缀",
            sfSymbol: "square.grid.2x2",
            category: .modeSwitch,
            hints: [
                KeyHint(id: "id-ins", keyLabel: "i / a / o", title: "进入插入模式", detail: "i 光标前 · a 光标后 · o 下方新行 · O 上方新行", category: .modeSwitch, priority: 93, triggerTokens: [.char("i")], physicalKeys: [.i, .a, .o], keycapMicroHint: "插入"),
                KeyHint(id: "id-vis", keyLabel: "v / V / ⌃V", title: "进入可视选择", detail: "v 字符选 · V 整行选 · ⌃V 矩形块选", category: .modeSwitch, priority: 91, triggerTokens: [.char("v")], physicalKeys: [.v], keycapMicroHint: "选择"),
                KeyHint(id: "id-prefix", keyLabel: "g / z / \"", title: "扩展前缀命令", detail: "gg 首行 · zz 居中 · \"+y 系统剪贴板", category: .prefix, priority: 89, triggerTokens: [.char("g")], physicalKeys: [.g, .z, .quote], keycapMicroHint: "前缀"),
                KeyHint(id: "id-cmd", keyLabel: ": / /", title: "命令行与全文搜索", detail: ":wq 保存退出 · /关键词 向下搜索 · ? 向上搜索", category: .prefix, priority: 87, triggerTokens: [.char(":")], physicalKeys: [.semicolon, .slash], keycapMicroHint: "命令")
            ]
        )

        let groups = [countAndOp, motionGroup, modeAndPrefix]
        return GrammarSnapshot(
            mode: mode,
            sequenceTokens: sequenceTokens,
            sequenceText: "",
            phaseBadge: "Normal 就绪",
            headline: "准备就绪 · 输入数字、操作符或移动键开始语法组合",
            subheadline: "试试按下「6」或「d」，右侧将实时给出可关联的后继按键与示例（按住 ⌃ 可看 Control 快捷键）",
            formulaSlots: [
                FormulaSlot(id: "count", label: "计数 (可选)", value: "1–9", status: .empty, category: .count),
                FormulaSlot(id: "op", label: "动词 / 操作符", value: "d / c / y", status: .empty, category: .operatorEdit),
                FormulaSlot(id: "obj", label: "范围 / 对象", value: "w / ↓ / i\"", status: .empty, category: .motion)
            ],
            hintGroups: groups,
            keyHighlights: buildHighlights(from: groups),
            dimNonHighlightedKeys: false,
            heldModifiers: heldModifiers,
            lastCompleted: lastCompleted,
            recentHistory: recentHistory,
            commandLineText: commandLineText
        )
    }

    private func buildInsertSnapshot(seqText: String) -> GrammarSnapshot {
        let exitGroup = HintGroup(
            id: "ins-exit",
            title: "返回 Normal 模式",
            sfSymbol: "escape",
            category: .modeSwitch,
            hints: [
                KeyHint(id: "ins-esc", keyLabel: "Esc / ⌃[", title: "退出插入模式", detail: "返回 Normal 模式以继续使用 Vim 语法组合", category: .modeSwitch, priority: 100, triggerTokens: [.escape], physicalKeys: [.escape, .leftBracket], keycapMicroHint: "返回"),
                KeyHint(id: "ins-co", keyLabel: "⌃O", title: "临时执行单条 Normal 命令", detail: "执行完一条移动/编辑命令后自动回到插入模式", category: .modeSwitch, priority: 90, triggerTokens: [.ctrl("o")], physicalKeys: [.o], requiresControl: true, keycapMicroHint: "临时")
            ]
        )
        let editGroup = HintGroup(
            id: "ins-edit",
            title: "插入模式高效编辑快捷键",
            sfSymbol: "keyboard",
            category: .operatorEdit,
            hints: [
                KeyHint(id: "ins-cw", keyLabel: "⌃W", title: "删除前一个单词", detail: "比连按 Backspace 快得多的整词回删", category: .operatorEdit, priority: 96, triggerTokens: [.ctrl("w")], physicalKeys: [.w], requiresControl: true, keycapMicroHint: "删词"),
                KeyHint(id: "ins-cu", keyLabel: "⌃U", title: "删除至当前行首", detail: "一键清空本行已输入文字", category: .operatorEdit, priority: 92, triggerTokens: [.ctrl("u")], physicalKeys: [.u], requiresControl: true, keycapMicroHint: "清行"),
                KeyHint(id: "ins-cr", keyLabel: "⌃R", title: "粘贴寄存器内容", detail: "如 ⌃R + 直接在插入模式粘贴系统剪贴板", category: .action, priority: 88, triggerTokens: [.ctrl("r")], physicalKeys: [.r], requiresControl: true, keycapMicroHint: "粘贴"),
                KeyHint(id: "ins-cnp", keyLabel: "⌃N / ⌃P", title: "触发上下文补全", detail: "向下 / 向上循环选择自动补全候选词", category: .action, priority: 84, triggerTokens: [.ctrl("n")], physicalKeys: [.n, .p], requiresControl: true, keycapMicroHint: "补全")
            ]
        )
        let groups = [exitGroup, editGroup]
        return GrammarSnapshot(
            mode: mode,
            sequenceTokens: sequenceTokens,
            sequenceText: seqText,
            phaseBadge: "插入文本中",
            headline: "当前处于 INSERT 插入模式 · 正在自由输入文本",
            subheadline: "按 Esc 或 ⌃[ 返回 Normal 模式；也可使用 ⌃W / ⌃U 快速回删",
            formulaSlots: [
                FormulaSlot(id: "mode", label: "当前模式", value: "INSERT", status: .filled, category: .modeSwitch),
                FormulaSlot(id: "exit", label: "返回命令态", value: "Esc / ⌃[", status: .active, category: .modeSwitch)
            ],
            hintGroups: groups,
            keyHighlights: buildHighlights(from: groups),
            dimNonHighlightedKeys: false,
            heldModifiers: heldModifiers,
            lastCompleted: lastCompleted,
            recentHistory: recentHistory,
            commandLineText: commandLineText
        )
    }

    private func buildReplaceSnapshot(seqText: String) -> GrammarSnapshot {
        let group = HintGroup(
            id: "rep-group",
            title: "连续覆盖模式 (Replace)",
            sfSymbol: "square.and.pencil",
            category: .operatorEdit,
            hints: [
                KeyHint(id: "rep-esc", keyLabel: "Esc", title: "结束替换返回 Normal", detail: "退出连续覆盖模式", category: .modeSwitch, priority: 100, triggerTokens: [.escape], physicalKeys: [.escape], keycapMicroHint: "退出"),
                KeyHint(id: "rep-bs", keyLabel: "⌫", title: "撤销覆盖并恢复原字符", detail: "退格不会删字符，而是还原刚才被覆盖的原文", category: .operatorEdit, priority: 94, triggerTokens: [.backspace], physicalKeys: [.delete], keycapMicroHint: "还原")
            ]
        )
        return GrammarSnapshot(
            mode: mode,
            sequenceTokens: sequenceTokens,
            sequenceText: seqText,
            phaseBadge: "覆盖替换中",
            headline: "REPLACE 替换模式 · 输入的字符将逐个覆盖原文",
            subheadline: "按 ⌫ 可还原原字符，按 Esc 返回 Normal 模式",
            formulaSlots: [
                FormulaSlot(id: "rep", label: "模式", value: "REPLACE", status: .filled, category: .operatorEdit),
                FormulaSlot(id: "esc", label: "退出", value: "Esc", status: .active, category: .modeSwitch)
            ],
            hintGroups: [group],
            keyHighlights: buildHighlights(from: [group]),
            dimNonHighlightedKeys: false,
            heldModifiers: heldModifiers,
            lastCompleted: lastCompleted,
            recentHistory: recentHistory,
            commandLineText: commandLineText
        )
    }

    private func buildVisualSnapshot(seqText: String) -> GrammarSnapshot {
        if let prefix = pendingPrefix, case .textObject(let inner) = prefix {
            return buildNormalPrefixSnapshot(prefix: .textObject(inner: inner), seqText: seqText)
        }

        let opGroup = HintGroup(
            id: "vis-op",
            title: "对当前选区执行操作",
            sfSymbol: "selection.pin.in.out",
            category: .operatorEdit,
            hints: [
                KeyHint(id: "vo-d", keyLabel: "d / x", title: "删除选中区域", detail: "删除高亮内容并存入默认寄存器", category: .operatorEdit, priority: 100, triggerTokens: [.char("d")], physicalKeys: [.d, .x], keycapMicroHint: "删"),
                KeyHint(id: "vo-y", keyLabel: "y", title: "复制选中区域", detail: "复制高亮选区并返回 Normal", category: .operatorEdit, priority: 98, triggerTokens: [.char("y")], physicalKeys: [.y], keycapMicroHint: "复"),
                KeyHint(id: "vo-c", keyLabel: "c", title: "修改选中区域", detail: "删除选区并立即进入插入模式", category: .operatorEdit, priority: 96, triggerTokens: [.char("c")], physicalKeys: [.c], keycapMicroHint: "改"),
                KeyHint(id: "vo-indent", keyLabel: "> / < / =", title: "缩进 / 自动对齐", detail: "> 右缩进 · < 左缩进 · = 自动格式化", category: .operatorEdit, priority: 90, triggerTokens: [.char(">")], physicalKeys: [.period, .comma, .equal], keycapMicroHint: "缩进"),
                KeyHint(id: "vo-case", keyLabel: "u / U / ~", title: "转换大小写", detail: "u 全小写 · U 全大写 · ~ 翻转大小写", category: .action, priority: 86, triggerTokens: [.char("U")], physicalKeys: [.u, .grave], keycapMicroHint: "大小写"),
                KeyHint(id: "vo-p", keyLabel: "p", title: "粘贴替换选区", detail: "用剪贴板内容直接替换当前选中文本", category: .action, priority: 88, triggerTokens: [.char("p")], physicalKeys: [.p], keycapMicroHint: "替贴")
            ]
        )
        let extGroup = HintGroup(
            id: "vis-ext",
            title: "扩展或调整选区范围",
            sfSymbol: "arrow.up.left.and.arrow.down.right",
            category: .motion,
            hints: [
                KeyHint(id: "ve-move", keyLabel: "←↓↑→ / hjkl / w", title: "移动扩展选区", detail: "可使用方向键、单词键、$ / 0 / G 甚至前置计数", category: .motion, priority: 94, triggerTokens: [.down], physicalKeys: [.leftArrow, .downArrow, .upArrow, .rightArrow, .h, .j, .k, .l, .w], keycapMicroHint: "扩选"),
                KeyHint(id: "ve-obj", keyLabel: "i / a", title: "按文本对象选中", detail: "iw 选整词 · i\" 选引号内 · i{ 选花括号块", category: .textObject, priority: 95, triggerTokens: [.char("i")], physicalKeys: [.i, .a], keycapMicroHint: "对象"),
                KeyHint(id: "ve-o", keyLabel: "o", title: "切换选区首尾端点", detail: "把光标跳到选区另一端以便向反方向扩选", category: .motion, priority: 84, triggerTokens: [.char("o")], physicalKeys: [.o], keycapMicroHint: "换端"),
                KeyHint(id: "ve-esc", keyLabel: "Esc", title: "取消选区", detail: "退出可视模式回到 Normal", category: .modeSwitch, priority: 82, triggerTokens: [.escape], physicalKeys: [.escape], keycapMicroHint: "退出")
            ]
        )
        let groups = [opGroup, extGroup]
        return GrammarSnapshot(
            mode: mode,
            sequenceTokens: sequenceTokens,
            sequenceText: seqText,
            phaseBadge: mode.chineseName,
            headline: "正在\(mode.chineseName) · 扩展选区后按 d / y / c 处理",
            subheadline: "按 i / a 可快速选中括号或引号内的语义块，按 o 切换选区端点",
            formulaSlots: [
                FormulaSlot(id: "vis", label: "选区模式", value: mode.badgeTitle, status: .filled, category: .textObject),
                FormulaSlot(id: "range", label: "扩选 / 动作", value: count1.isEmpty ? "移动或 d/y/c" : "计数 ×\(count1)", status: .active, category: .operatorEdit)
            ],
            hintGroups: groups,
            keyHighlights: buildHighlights(from: groups),
            dimNonHighlightedKeys: false,
            heldModifiers: heldModifiers,
            lastCompleted: lastCompleted,
            recentHistory: recentHistory,
            commandLineText: commandLineText
        )
    }

    private func buildCommandSnapshot() -> GrammarSnapshot {
        let typed = commandLineText.dropFirst().lowercased()
        let catalog: [(cmd: String, title: String, detail: String, cat: HintCategory)] = [
            (":w", "保存当前文件", "将修改写入磁盘", .action),
            (":q", "关闭当前窗口", "若有未保存修改会提示", .action),
            (":wq", "保存并退出", "最常用的退出组合 (等效 :x)", .action),
            (":q!", "强制放弃修改退出", "不保存直接关闭窗口", .operatorEdit),
            (":%s/旧/新/g", "全文查找替换", "末尾加 c 可逐个确认 (:%s/旧/新/gc)", .operatorEdit),
            (":noh", "清除搜索高亮", "取消上次 / 搜索留下的高亮背景", .window),
            (":vs <文件>", "垂直分屏打开", "左右并排对照代码", .window),
            (":sp <文件>", "水平分屏打开", "上下分屏对照代码", .window),
            (":set number", "显示行号", ":set rnu 开启相对行号 (配合计数神器!)", .prefix),
            (":bn / :bp", "切换缓冲区文件", "在已打开的多个 Buffer 间切换", .motion)
        ]

        let filtered = typed.isEmpty
            ? catalog
            : catalog.filter { $0.cmd.lowercased().contains(typed) || $0.title.lowercased().contains(typed) }

        let hints = (filtered.isEmpty ? catalog : filtered).enumerated().map { idx, item in
            KeyHint(
                id: "cmd-\(idx)",
                keyLabel: item.cmd,
                title: item.title,
                detail: item.detail,
                category: item.cat,
                priority: 90 - idx
            )
        }

        let group = HintGroup(
            id: "cmd-hints",
            title: typed.isEmpty ? "常用 Ex 命令行指令" : "匹配的命令行指令",
            subtitle: "按 ⏎ 执行 · 按 Esc 取消",
            sfSymbol: "terminal",
            category: .prefix,
            hints: hints
        )

        let highlights: [PhysicalKeyID: KeyboardKeyVisual] = [
            .returnKey: KeyboardKeyVisual(category: .modeSwitch, microHint: "执行", isPrimary: true, hintTitle: "执行命令", hintDetail: "按 Return 执行 \(commandLineText)"),
            .escape: KeyboardKeyVisual(category: .operatorEdit, microHint: "取消", isPrimary: true, hintTitle: "取消命令", hintDetail: "按 Esc 返回 Normal"),
            .delete: KeyboardKeyVisual(category: .action, microHint: "退格", isPrimary: false, hintTitle: "删除字符", hintDetail: "退格修改命令")
        ]

        return GrammarSnapshot(
            mode: mode,
            sequenceTokens: sequenceTokens,
            sequenceText: commandLineText,
            phaseBadge: "命令行模式",
            headline: "正在输入指令：\(commandLineText)",
            subheadline: "按 ⏎ 回车执行，按 Esc 取消并返回 Normal 模式",
            formulaSlots: [
                FormulaSlot(id: "cmd", label: "命令行", value: commandLineText, status: .active, category: .count),
                FormulaSlot(id: "exec", label: "确认", value: "⏎ 执行", status: .empty, category: .modeSwitch)
            ],
            hintGroups: [group],
            keyHighlights: highlights,
            dimNonHighlightedKeys: false,
            heldModifiers: heldModifiers,
            lastCompleted: lastCompleted,
            recentHistory: recentHistory,
            commandLineText: commandLineText
        )
    }

    private func buildSearchSnapshot() -> GrammarSnapshot {
        let forward = (mode == .searchForward)
        let group = HintGroup(
            id: "search-hints",
            title: forward ? "向下搜索模式 (/)" : "向上搜索模式 (?)",
            sfSymbol: "magnifyingglass",
            category: .motion,
            hints: [
                KeyHint(id: "sr-enter", keyLabel: "⏎", title: "确认并跳转到匹配项", detail: "支持正则表达式搜索", category: .modeSwitch, priority: 100, triggerTokens: [.enter], physicalKeys: [.returnKey], keycapMicroHint: "搜索"),
                KeyHint(id: "sr-nN", keyLabel: "n / N", title: "搜索后切换匹配项", detail: "回车后按 n 跳下一个，按 N 跳上一个", category: .motion, priority: 90, physicalKeys: [.n], keycapMicroHint: "下个"),
                KeyHint(id: "sr-esc", keyLabel: "Esc", title: "取消搜索", detail: "返回 Normal 模式", category: .operatorEdit, priority: 88, triggerTokens: [.escape], physicalKeys: [.escape], keycapMicroHint: "取消")
            ]
        )
        return GrammarSnapshot(
            mode: mode,
            sequenceTokens: sequenceTokens,
            sequenceText: commandLineText,
            phaseBadge: forward ? "向下搜索 /" : "向上搜索 ?",
            headline: "输入关键词：\(commandLineText)",
            subheadline: "按 ⏎ 执行查找，之后可用 n / N 在结果间跳转",
            formulaSlots: [
                FormulaSlot(id: "sr", label: "搜索词", value: commandLineText, status: .active, category: .motion),
                FormulaSlot(id: "go", label: "执行", value: "⏎ 查找", status: .empty, category: .modeSwitch)
            ],
            hintGroups: [group],
            keyHighlights: buildHighlights(from: [group]),
            dimNonHighlightedKeys: false,
            heldModifiers: heldModifiers,
            lastCompleted: lastCompleted,
            recentHistory: recentHistory,
            commandLineText: commandLineText
        )
    }

    private func buildHighlights(from groups: [HintGroup]) -> [PhysicalKeyID: KeyboardKeyVisual] {
        var result: [PhysicalKeyID: (priority: Int, visual: KeyboardKeyVisual)] = [:]
        for group in groups {
            for hint in group.hints {
                for key in hint.physicalKeys {
                    let visual = KeyboardKeyVisual(
                        category: hint.category,
                        microHint: hint.keycapMicroHint,
                        requiresShift: hint.requiresShift,
                        requiresControl: hint.requiresControl,
                        isPrimary: hint.priority >= 88,
                        hintTitle: hint.title,
                        hintDetail: hint.detail
                    )
                    if let existing = result[key] {
                        if hint.priority > existing.priority {
                            result[key] = (hint.priority, visual)
                        }
                    } else {
                        result[key] = (hint.priority, visual)
                    }
                }
            }
        }
        return result.mapValues(\.visual)
    }
}
