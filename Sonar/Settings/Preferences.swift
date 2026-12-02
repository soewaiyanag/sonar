import AppKit

enum EffectStyle: String, CaseIterable, Identifiable {
    case bloom, glow, letterPop, spark, equalizer
    var id: String { rawValue }

    var title: String {
        switch self {
        case .bloom: "Bloom"
        case .glow: "Glow"
        case .letterPop: "Letter pop"
        case .spark: "Spark"
        case .equalizer: "Equalizer"
        }
    }
}

enum ColorTheme: String, CaseIterable, Identifiable {
    case aurora, sonarGreen, rainbow, neon, redBlue
    var id: String { rawValue }

    var title: String {
        switch self {
        case .aurora: "Aurora"
        case .sonarGreen: "Sonar green"
        case .rainbow: "Rainbow by position"
        case .neon: "Single neon color"
        case .redBlue: "Red / blue"
        }
    }
}

enum PreferenceRange {
    static let size = 0.5...2.0
    static let fadeSpeed = 0.5...2.0
    static let nudgePoints = 2.0
    static let coarseNudgePoints = 10.0
}

private enum Palette {
    static let auroraCyan = NSColor(red: 0.0, green: 0.9, blue: 1.0, alpha: 1)
    static let auroraViolet = NSColor(red: 0.55, green: 0.45, blue: 1.0, alpha: 1)
    static let auroraMagenta = NSColor(red: 1.0, green: 0.15, blue: 0.65, alpha: 1)
    static let sonarGreen = NSColor(red: 0.15, green: 1.0, blue: 0.45, alpha: 1)
    static let red = NSColor(red: 1.0, green: 0.15, blue: 0.25, alpha: 1)
    static let blue = NSColor(red: 0.2, green: 0.45, blue: 1.0, alpha: 1)
    static let rainbowHueSpan = 0.8  // stops short of wrapping back to red
}

final class Preferences: ObservableObject {
    static let shared = Preferences()

    private enum Key {
        static let style = "effectStyle", theme = "colorTheme", neonHue = "neonHue", size = "effectSize"
        static let fade = "fadeSpeed", saver = "batterySaver", nudges = "keyNudges"
    }

    private let defaults = UserDefaults.standard

    @Published var effectStyle: EffectStyle { didSet { defaults.set(effectStyle.rawValue, forKey: Key.style) } }
    @Published var colorTheme: ColorTheme { didSet { defaults.set(colorTheme.rawValue, forKey: Key.theme) } }
    @Published var neonHue: Double { didSet { defaults.set(neonHue, forKey: Key.neonHue) } }
    @Published var effectSize: Double { didSet { defaults.set(effectSize, forKey: Key.size) } }
    @Published var fadeSpeed: Double { didSet { defaults.set(fadeSpeed, forKey: Key.fade) } }
    @Published var batterySaver: Bool { didSet { defaults.set(batterySaver, forKey: Key.saver) } }
    @Published private(set) var nudges: [Int: Double]

    // Not persisted.
    @Published var isPaused = false
    @Published var calibrating = false
    @Published var lastKeyCode: Int?
    var onNudge: ((Int) -> Void)?

    private init() {
        effectStyle = defaults.string(forKey: Key.style).flatMap(EffectStyle.init) ?? .bloom
        colorTheme = defaults.string(forKey: Key.theme).flatMap(ColorTheme.init) ?? .aurora
        neonHue = defaults.object(forKey: Key.neonHue) as? Double ?? 0.85
        effectSize = defaults.object(forKey: Key.size) as? Double ?? 1
        fadeSpeed = defaults.object(forKey: Key.fade) as? Double ?? 1
        batterySaver = defaults.object(forKey: Key.saver) as? Bool ?? true
        let stored = defaults.dictionary(forKey: Key.nudges) as? [String: Double] ?? [:]
        nudges = Dictionary(uniqueKeysWithValues: stored.compactMap { key, value in Int(key).map { ($0, value) } })
    }

    func color(atFraction fraction: Double) -> NSColor {
        switch colorTheme {
        case .aurora:
            fraction < 0.5
                ? Palette.auroraCyan.blended(withFraction: fraction * 2, of: Palette.auroraViolet) ?? Palette.auroraCyan
                : Palette.auroraViolet.blended(withFraction: (fraction - 0.5) * 2, of: Palette.auroraMagenta) ?? Palette.auroraViolet
        case .sonarGreen: Palette.sonarGreen
        case .rainbow: NSColor(hue: fraction * Palette.rainbowHueSpan, saturation: 1, brightness: 1, alpha: 1)
        case .neon: NSColor(hue: neonHue, saturation: 1, brightness: 1, alpha: 1)
        case .redBlue: Palette.red.blended(withFraction: fraction, of: Palette.blue) ?? Palette.red
        }
    }

    func nudge(_ keyCode: Int, byPoints points: Double) {
        nudges[keyCode, default: 0] += points / TouchBarMetrics.width
        saveNudges()
        onNudge?(keyCode)
    }

    func resetNudge(_ keyCode: Int) {
        nudges[keyCode] = nil
        saveNudges()
        onNudge?(keyCode)
    }

    func resetAllNudges() {
        nudges = [:]
        saveNudges()
    }

    private func saveNudges() {
        defaults.set(Dictionary(uniqueKeysWithValues: nudges.map { (String($0.key), $0.value) }), forKey: Key.nudges)
    }
}
