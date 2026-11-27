import Foundation

enum EffectStyle: String, CaseIterable {
    case ping, glow, letterPop, spark, equalizer

    var title: String {
        switch self {
        case .ping: "Ping"
        case .glow: "Glow"
        case .letterPop: "Letter pop"
        case .spark: "Spark"
        case .equalizer: "Equalizer"
        }
    }
}

enum Preferences {
    private static let effectStyleKey = "effectStyle"

    static var effectStyle: EffectStyle {
        get { UserDefaults.standard.string(forKey: effectStyleKey).flatMap(EffectStyle.init) ?? .ping }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: effectStyleKey) }
    }
}
