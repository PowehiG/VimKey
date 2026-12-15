import Foundation

public struct KeyboardKeySpec: Sendable, Equatable, Identifiable {
    public enum LabelStyle: Sendable, Equatable {
        case letter(String)
        case dual(primary: String, shifted: String)
        case modifier(symbol: String?, label: String, alignTrailing: Bool)
        case symbolOnly(String)
    }

    public let id: PhysicalKeyID
    public let labelStyle: LabelStyle
    public let widthUnits: Double
    public let primaryToken: KeyToken?
    public let shiftedToken: KeyToken?

    public init(
        id: PhysicalKeyID,
        labelStyle: LabelStyle,
        widthUnits: Double = 1.0,
        primaryToken: KeyToken? = nil,
        shiftedToken: KeyToken? = nil
    ) {
        self.id = id
        self.labelStyle = labelStyle
        self.widthUnits = widthUnits
        self.primaryToken = primaryToken
        self.shiftedToken = shiftedToken
    }
}

public enum MacBookKeyboardLayout {
    public static let totalUnits: Double = 14.5

    public static let escapeKey = KeyboardKeySpec(
        id: .escape,
        labelStyle: .modifier(symbol: nil, label: "esc", alignTrailing: false),
        widthUnits: 1.5,
        primaryToken: .escape,
        shiftedToken: .escape
    )

    /// Rows 1 through 4 (each strictly sums to 14.5 units).
    public static let mainRows: [[KeyboardKeySpec]] = [
        // Row 1: Numbers (14.5u)
        [
            .init(id: .grave, labelStyle: .dual(primary: "`", shifted: "~"), primaryToken: .char("`"), shiftedToken: .char("~")),
            .init(id: .digit1, labelStyle: .dual(primary: "1", shifted: "!"), primaryToken: .char("1"), shiftedToken: .char("!")),
            .init(id: .digit2, labelStyle: .dual(primary: "2", shifted: "@"), primaryToken: .char("2"), shiftedToken: .char("@")),
            .init(id: .digit3, labelStyle: .dual(primary: "3", shifted: "#"), primaryToken: .char("3"), shiftedToken: .char("#")),
            .init(id: .digit4, labelStyle: .dual(primary: "4", shifted: "$"), primaryToken: .char("4"), shiftedToken: .char("$")),
            .init(id: .digit5, labelStyle: .dual(primary: "5", shifted: "%"), primaryToken: .char("5"), shiftedToken: .char("%")),
            .init(id: .digit6, labelStyle: .dual(primary: "6", shifted: "^"), primaryToken: .char("6"), shiftedToken: .char("^")),
            .init(id: .digit7, labelStyle: .dual(primary: "7", shifted: "&"), primaryToken: .char("7"), shiftedToken: .char("&")),
            .init(id: .digit8, labelStyle: .dual(primary: "8", shifted: "*"), primaryToken: .char("8"), shiftedToken: .char("*")),
            .init(id: .digit9, labelStyle: .dual(primary: "9", shifted: "("), primaryToken: .char("9"), shiftedToken: .char("(")),
            .init(id: .digit0, labelStyle: .dual(primary: "0", shifted: ")"), primaryToken: .char("0"), shiftedToken: .char(")")),
            .init(id: .minus, labelStyle: .dual(primary: "-", shifted: "_"), primaryToken: .char("-"), shiftedToken: .char("_")),
            .init(id: .equal, labelStyle: .dual(primary: "=", shifted: "+"), primaryToken: .char("="), shiftedToken: .char("+")),
            .init(id: .delete, labelStyle: .modifier(symbol: "⌫", label: "delete", alignTrailing: true), widthUnits: 1.5, primaryToken: .backspace, shiftedToken: .backspace)
        ],
        // Row 2: QWERTY (14.5u)
        [
            .init(id: .tab, labelStyle: .modifier(symbol: "⇥", label: "tab", alignTrailing: false), widthUnits: 1.5, primaryToken: .tab, shiftedToken: .tab),
            .init(id: .q, labelStyle: .letter("Q"), primaryToken: .char("q"), shiftedToken: .char("Q")),
            .init(id: .w, labelStyle: .letter("W"), primaryToken: .char("w"), shiftedToken: .char("W")),
            .init(id: .e, labelStyle: .letter("E"), primaryToken: .char("e"), shiftedToken: .char("E")),
            .init(id: .r, labelStyle: .letter("R"), primaryToken: .char("r"), shiftedToken: .char("R")),
            .init(id: .t, labelStyle: .letter("T"), primaryToken: .char("t"), shiftedToken: .char("T")),
            .init(id: .y, labelStyle: .letter("Y"), primaryToken: .char("y"), shiftedToken: .char("Y")),
            .init(id: .u, labelStyle: .letter("U"), primaryToken: .char("u"), shiftedToken: .char("U")),
            .init(id: .i, labelStyle: .letter("I"), primaryToken: .char("i"), shiftedToken: .char("I")),
            .init(id: .o, labelStyle: .letter("O"), primaryToken: .char("o"), shiftedToken: .char("O")),
            .init(id: .p, labelStyle: .letter("P"), primaryToken: .char("p"), shiftedToken: .char("P")),
            .init(id: .leftBracket, labelStyle: .dual(primary: "[", shifted: "{"), primaryToken: .char("["), shiftedToken: .char("{")),
            .init(id: .rightBracket, labelStyle: .dual(primary: "]", shifted: "}"), primaryToken: .char("]"), shiftedToken: .char("}")),
            .init(id: .backslash, labelStyle: .dual(primary: "\\", shifted: "|"), primaryToken: .char("\\"), shiftedToken: .char("|"))
        ],
        // Row 3: ASDF (14.5u)
        [
            .init(id: .capsLock, labelStyle: .modifier(symbol: "⇪", label: "caps", alignTrailing: false), widthUnits: 1.75),
            .init(id: .a, labelStyle: .letter("A"), primaryToken: .char("a"), shiftedToken: .char("A")),
            .init(id: .s, labelStyle: .letter("S"), primaryToken: .char("s"), shiftedToken: .char("S")),
            .init(id: .d, labelStyle: .letter("D"), primaryToken: .char("d"), shiftedToken: .char("D")),
            .init(id: .f, labelStyle: .letter("F"), primaryToken: .char("f"), shiftedToken: .char("F")),
            .init(id: .g, labelStyle: .letter("G"), primaryToken: .char("g"), shiftedToken: .char("G")),
            .init(id: .h, labelStyle: .letter("H"), primaryToken: .char("h"), shiftedToken: .char("H")),
            .init(id: .j, labelStyle: .letter("J"), primaryToken: .char("j"), shiftedToken: .char("J")),
            .init(id: .k, labelStyle: .letter("K"), primaryToken: .char("k"), shiftedToken: .char("K")),
            .init(id: .l, labelStyle: .letter("L"), primaryToken: .char("l"), shiftedToken: .char("L")),
            .init(id: .semicolon, labelStyle: .dual(primary: ";", shifted: ":"), primaryToken: .char(";"), shiftedToken: .char(":")),
            .init(id: .quote, labelStyle: .dual(primary: "'", shifted: "\""), primaryToken: .char("'"), shiftedToken: .char("\"")),
            .init(id: .returnKey, labelStyle: .modifier(symbol: "⏎", label: "return", alignTrailing: true), widthUnits: 1.75, primaryToken: .enter, shiftedToken: .enter)
        ],
        // Row 4: ZXCV (14.5u)
        [
            .init(id: .leftShift, labelStyle: .modifier(symbol: "⇧", label: "shift", alignTrailing: false), widthUnits: 2.25),
            .init(id: .z, labelStyle: .letter("Z"), primaryToken: .char("z"), shiftedToken: .char("Z")),
            .init(id: .x, labelStyle: .letter("X"), primaryToken: .char("x"), shiftedToken: .char("X")),
            .init(id: .c, labelStyle: .letter("C"), primaryToken: .char("c"), shiftedToken: .char("C")),
            .init(id: .v, labelStyle: .letter("V"), primaryToken: .char("v"), shiftedToken: .char("V")),
            .init(id: .b, labelStyle: .letter("B"), primaryToken: .char("b"), shiftedToken: .char("B")),
            .init(id: .n, labelStyle: .letter("N"), primaryToken: .char("n"), shiftedToken: .char("N")),
            .init(id: .m, labelStyle: .letter("M"), primaryToken: .char("m"), shiftedToken: .char("M")),
            .init(id: .comma, labelStyle: .dual(primary: ",", shifted: "<"), primaryToken: .char(","), shiftedToken: .char("<")),
            .init(id: .period, labelStyle: .dual(primary: ".", shifted: ">"), primaryToken: .char("."), shiftedToken: .char(">")),
            .init(id: .slash, labelStyle: .dual(primary: "/", shifted: "?"), primaryToken: .char("/"), shiftedToken: .char("?")),
            .init(id: .rightShift, labelStyle: .modifier(symbol: "⇧", label: "shift", alignTrailing: true), widthUnits: 2.25)
        ]
    ]

    /// Row 5 left keys before the inverted-T arrow cluster (sums to 11.5u; arrow cluster takes 3.0u = 14.5u).
    public static let bottomLeftKeys: [KeyboardKeySpec] = [
        .init(id: .fn, labelStyle: .modifier(symbol: "🌐", label: "fn", alignTrailing: false), widthUnits: 1.0),
        .init(id: .control, labelStyle: .modifier(symbol: "⌃", label: "control", alignTrailing: false), widthUnits: 1.0),
        .init(id: .option, labelStyle: .modifier(symbol: "⌥", label: "option", alignTrailing: false), widthUnits: 1.0),
        .init(id: .leftCommand, labelStyle: .modifier(symbol: "⌘", label: "command", alignTrailing: true), widthUnits: 1.25),
        .init(id: .space, labelStyle: .symbolOnly(""), widthUnits: 5.0, primaryToken: .space, shiftedToken: .space),
        .init(id: .rightCommand, labelStyle: .modifier(symbol: "⌘", label: "command", alignTrailing: false), widthUnits: 1.25),
        .init(id: .rightOption, labelStyle: .modifier(symbol: "⌥", label: "option", alignTrailing: false), widthUnits: 1.0)
    ]

    public static let leftArrowKey = KeyboardKeySpec(
        id: .leftArrow,
        labelStyle: .symbolOnly("◀"),
        widthUnits: 1.0,
        primaryToken: .left,
        shiftedToken: .left
    )

    public static let upArrowKey = KeyboardKeySpec(
        id: .upArrow,
        labelStyle: .symbolOnly("▲"),
        widthUnits: 1.0,
        primaryToken: .up,
        shiftedToken: .up
    )

    public static let downArrowKey = KeyboardKeySpec(
        id: .downArrow,
        labelStyle: .symbolOnly("▼"),
        widthUnits: 1.0,
        primaryToken: .down,
        shiftedToken: .down
    )

    public static let rightArrowKey = KeyboardKeySpec(
        id: .rightArrow,
        labelStyle: .symbolOnly("▶"),
        widthUnits: 1.0,
        primaryToken: .right,
        shiftedToken: .right
    )
}
