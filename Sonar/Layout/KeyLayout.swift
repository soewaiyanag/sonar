import Foundation

/// Maps macOS virtual keycodes (layout-independent, ANSI positions) to a horizontal position on
/// the Touch Bar. All distances are in key units (1u = one standard key width) measured from the
/// left edge of the 13-inch MacBook Pro keyboard.
enum KeyLayout {
    // Fitted to a video and to in-app calibration of a 2020 13-inch MacBook Pro: Esc sits left of the bar, so it starts
    // part-way along the keyboard. Keys left of it (like `) pin to the bar's left edge.
    private static let touchBarStartUnits = 1.26
    private static let touchBarWidthUnits = 13.4

    // Left edge of each row's first 1u key. The stagger is what makes rows line up like the real keys.
    private static let numberRowOffset = 0.0
    private static let topRowOffset = 1.5
    private static let homeRowOffset = 1.75
    private static let bottomRowOffset = 2.25

    private struct Row {
        let offset: Double
        let keyCodes: [Int]
        let labels: String  // physical key caps, only used to name a key in calibration
    }

    private static let rows = [
        Row(offset: numberRowOffset, keyCodes: [50, 18, 19, 20, 21, 23, 22, 26, 28, 25, 29, 27, 24], labels: "`1234567890-="),
        Row(offset: topRowOffset, keyCodes: [12, 13, 14, 15, 17, 16, 32, 34, 31, 35, 33, 30, 42], labels: "QWERTYUIOP[]\\"),
        Row(offset: homeRowOffset, keyCodes: [0, 1, 2, 3, 5, 4, 38, 40, 37, 41, 39], labels: "ASDFGHJKL;'"),
        Row(offset: bottomRowOffset, keyCodes: [6, 7, 8, 9, 11, 45, 46, 43, 47, 44], labels: "ZXCVBNM,./"),
    ]

    static let tabKeyCode = 48
    static let deleteKeyCode = 51
    static let returnKeyCode = 36
    static let spaceKeyCode = 49
    static let keypadEnterKeyCode = 76
    static let leftArrowKeyCode = 123
    static let rightArrowKeyCode = 124

    // Centres of wide keys, in units.
    private static let wideKeys: [Int: (centre: Double, label: String)] = [
        tabKeyCode: (0.75, "Tab"),
        deleteKeyCode: (13.75, "Delete"),
        returnKeyCode: (13.625, "Return"),
        spaceKeyCode: (7.0, "Space"),
    ]

    private static let centres: [Int: Double] = {
        var table = wideKeys.mapValues(\.centre)
        for row in rows {
            for (index, code) in row.keyCodes.enumerated() { table[code] = row.offset + Double(index) + 0.5 }
        }
        return table
    }()

    private static let names: [Int: String] = {
        var table = wideKeys.mapValues(\.label)
        for row in rows {
            for (code, label) in zip(row.keyCodes, row.labels) { table[code] = String(label) }
        }
        return table
    }()

    /// Position as a fraction (0…1) of the Touch Bar width including calibration, or nil for keys with no spot above them.
    static func position(forKeyCode code: Int) -> Double? {
        guard let centre = centres[code] else { return nil }
        let nudge = Preferences.shared.nudges[code, default: 0]
        return min(1, max(0, (centre - touchBarStartUnits) / touchBarWidthUnits + nudge))
    }

    static func label(forKeyCode code: Int) -> String { names[code] ?? "Key \(code)" }
}
