import Foundation

/// Maps macOS virtual keycodes (layout-independent, ANSI positions) to a horizontal position on
/// the Touch Bar. All distances are in key units (1u = one standard key width) measured from the
/// left edge of the 13-inch MacBook Pro keyboard; the Touch Bar spans the same width.
enum KeyLayout {
    static let keyboardWidthUnits = 14.5

    // Left edge of each row's first 1u key. The stagger is what makes rows line up like the real keys.
    private static let numberRowOffset = 0.0
    private static let topRowOffset = 1.5
    private static let homeRowOffset = 1.75
    private static let bottomRowOffset = 2.25

    private static let numberRow = [50, 18, 19, 20, 21, 23, 22, 26, 28, 25, 29, 27, 24]  // ` 1…0 - =
    private static let topRow = [12, 13, 14, 15, 17, 16, 32, 34, 31, 35, 33, 30, 42]     // q…p [ ] \
    private static let homeRow = [0, 1, 2, 3, 5, 4, 38, 40, 37, 41, 39]                  // a…l ; '
    private static let bottomRow = [6, 7, 8, 9, 11, 45, 46, 43, 47, 44]                  // z…m , . /

    // Centres of wide keys, in units.
    private static let tabCentre = 0.75
    private static let deleteCentre = 13.75
    private static let returnCentre = 13.625
    private static let spaceCentre = 7.0
    static let tabKeyCode = 48
    static let deleteKeyCode = 51
    static let returnKeyCode = 36
    static let spaceKeyCode = 49
    static let keypadEnterKeyCode = 76

    private static let centres: [Int: Double] = {
        var table: [Int: Double] = [
            tabKeyCode: tabCentre, deleteKeyCode: deleteCentre,
            returnKeyCode: returnCentre, spaceKeyCode: spaceCentre,
        ]
        let rows = [(numberRowOffset, numberRow), (topRowOffset, topRow),
                    (homeRowOffset, homeRow), (bottomRowOffset, bottomRow)]
        for (offset, keys) in rows {
            for (index, code) in keys.enumerated() { table[code] = offset + Double(index) + 0.5 }
        }
        return table
    }()

    /// Position as a fraction (0…1) of the Touch Bar width, or nil for keys with no spot above them.
    static func position(forKeyCode code: Int) -> Double? {
        centres[code].map { $0 / keyboardWidthUnits }
    }
}
