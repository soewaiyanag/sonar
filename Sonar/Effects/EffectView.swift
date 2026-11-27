import AppKit

enum TouchBarMetrics {
    static let width: CGFloat = 1085
    static let height: CGFloat = 30
    static let midY: CGFloat = height / 2
}

enum EffectLimits {
    static let maxShapeLayers = 48
    static let maxTextLayers = 10
    static let maxGradientLayers = 4
    static let sparkParticles = 8
}

enum Intensity {
    static let normal: CGFloat = 1
    static let shift: CGFloat = 1.6
}

enum PingStyle {
    static let ringRadius: CGFloat = 60
    static let lineWidth: CGFloat = 1.5
    static let startScale: CGFloat = 0.05
    static let duration: CFTimeInterval = 0.7
    static let echoDelay: CFTimeInterval = 0.15
    static let echoOpacity: Float = 0.4
}

enum GlowStyle {
    static let coreRadius: CGFloat = 12
    static let haloRadius: CGFloat = 26
    static let coreAlpha: CGFloat = 0.8
    static let haloAlpha: CGFloat = 0.25
    static let startScale: CGFloat = 0.6
    static let endScale: CGFloat = 1.2
    static let duration: CFTimeInterval = 0.5
    static let holdFadeIn: CFTimeInterval = 0.15
}

enum LetterStyle {
    static let fontSize: CGFloat = 16
    static let boxWidth: CGFloat = 40
    static let heightPerPoint: CGFloat = 1.4
    static let rise: CGFloat = 12
    static let duration: CFTimeInterval = 0.7
}

enum SparkStyle {
    static let dotDiameter: CGFloat = 3
    static let distance: CGFloat = 40
    static let verticalSquash: CGFloat = 0.35
    static let minDistanceFraction: CGFloat = 0.5
    static let endScale: CGFloat = 0.3
    static let duration: CFTimeInterval = 0.5
}

enum EqualizerStyle {
    static let barWidth: CGFloat = 4
    static let minHeightFraction: CGFloat = 0.55
    static let duration: CFTimeInterval = 0.4
}

enum SweepStyle {
    static let waveWidth: CGFloat = 420
    static let waveAlpha: CGFloat = 0.35
    static let waveDuration: CFTimeInterval = 0.9
    static let radarWidth: CGFloat = 140
    static let radarAlpha: CGFloat = 0.9
    static let radarDuration: CFTimeInterval = 0.8
}

enum HoldStyle {
    static let threshold: TimeInterval = 0.25
    static let maxDuration: TimeInterval = 10  // safety net if a key-up is never seen
}

enum RewindStyle {
    static let duration: CFTimeInterval = 0.25
}

private enum Sweep { case wave, radar }

/// Draws effects with Core Animation only. Nothing runs between keystrokes: no timer, no display link.
final class EffectView: NSView {
    private static let contentsScale: CGFloat = 2
    private static let centreFraction = 0.5

    private lazy var shapes = LayerPool(capacity: EffectLimits.maxShapeLayers, parent: layer!) {
        let layer = CAShapeLayer()
        layer.contentsScale = Self.contentsScale
        return layer
    }
    private lazy var texts = LayerPool(capacity: EffectLimits.maxTextLayers, parent: layer!) {
        let layer = CATextLayer()
        layer.contentsScale = Self.contentsScale
        layer.alignmentMode = .center
        return layer
    }
    private lazy var gradients = LayerPool(capacity: EffectLimits.maxGradientLayers, parent: layer!) {
        let layer = CAGradientLayer()
        layer.startPoint = CGPoint(x: 0, y: 0.5)
        layer.endPoint = CGPoint(x: 1, y: 0.5)
        return layer
    }

    // Set per keystroke before drawing, so each effect picks up the theme color for its position.
    private var color = NSColor.green
    private var lite = false
    private var lastEffect: [Lease] = []
    private var holdTimers: [Int: DispatchWorkItem] = [:]
    private var held: [Int: Lease] = [:]

    override var intrinsicContentSize: NSSize {
        NSSize(width: TouchBarMetrics.width, height: TouchBarMetrics.height)
    }

    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: TouchBarMetrics.width, height: TouchBarMetrics.height))
        wantsLayer = true
        layer?.masksToBounds = true
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    // MARK: Key handling

    func handle(_ event: KeyEvent) {
        guard event.isDown else { return endHold(keyCode: event.keyCode) }
        guard !event.isRepeat else { return }
        let prefs = Preferences.shared
        lite = PowerMonitor.shared.isSaving
        let style = lite ? EffectStyle.ping : prefs.effectStyle
        let shift = event.flags.contains(.maskShift) ? Intensity.shift : Intensity.normal
        let intensity = shift * CGFloat(prefs.effectSize)

        switch event.keyCode {
        case KeyLayout.deleteKeyCode:
            rewindLastEffect()
        case KeyLayout.spaceKeyCode:
            color = prefs.color(atFraction: Self.centreFraction)
            lastEffect = [sweep(.wave, intensity)].compactMap { $0 }
        case KeyLayout.returnKeyCode, KeyLayout.keypadEnterKeyCode:
            color = prefs.color(atFraction: Self.centreFraction)
            lastEffect = [sweep(.radar, intensity)].compactMap { $0 }
        default:
            guard let fraction = KeyLayout.position(forKeyCode: event.keyCode) else { return }
            let x = CGFloat(fraction) * TouchBarMetrics.width
            color = prefs.color(atFraction: fraction)
            lastEffect = run(style, x: x, intensity: intensity, character: event.character)
            if !lite { scheduleHold(keyCode: event.keyCode, x: x, intensity: intensity) }
        }
    }

    /// Calibration feedback: a plain ping at a key's current position.
    func previewPing(atFraction fraction: Double) {
        color = Preferences.shared.color(atFraction: fraction)
        lastEffect = ping(x: CGFloat(fraction) * TouchBarMetrics.width, intensity: 1)
    }

    private func run(_ style: EffectStyle, x: CGFloat, intensity k: CGFloat, character: String?) -> [Lease] {
        switch style {
        case .ping: ping(x: x, intensity: k)
        case .glow: glow(x: x, intensity: k)
        case .letterPop: letter(character, x: x, intensity: k)
        case .spark: spark(x: x, intensity: k)
        case .equalizer: equalizer(x: x, intensity: k)
        }
    }

    // MARK: Effects

    private func ping(x: CGFloat, intensity k: CGFloat) -> [Lease] {
        let rings = [(0.0, Float(1)), (PingStyle.echoDelay, PingStyle.echoOpacity)]
        return rings.prefix(lite ? 1 : rings.count).compactMap { delay, opacity in
            guard let lease = shapes.acquire() else { return nil }
            let diameter = PingStyle.ringRadius * 2
            prepare(lease, size: diameter, x: x, fill: nil, stroke: color, lineWidth: PingStyle.lineWidth * k)
            play(lease, [Track(keyPath: "transform.scale", from: PingStyle.startScale, to: k),
                         Track(keyPath: "opacity", from: opacity, to: 0)],
                 duration: PingStyle.duration, delay: delay)
            return lease
        }
    }

    private func glow(x: CGFloat, intensity k: CGFloat) -> [Lease] {
        [(GlowStyle.coreRadius, GlowStyle.coreAlpha), (GlowStyle.haloRadius, GlowStyle.haloAlpha)].compactMap { radius, alpha in
            guard let lease = shapes.acquire() else { return nil }
            prepare(lease, size: radius * 2 * k, x: x, fill: color.withAlphaComponent(min(1, alpha * k)))
            play(lease, [Track(keyPath: "transform.scale", from: GlowStyle.startScale, to: GlowStyle.endScale),
                         Track(keyPath: "opacity", from: 1, to: 0)],
                 duration: GlowStyle.duration)
            return lease
        }
    }

    private func letter(_ character: String?, x: CGFloat, intensity k: CGFloat) -> [Lease] {
        guard let character, let first = character.first, !first.isWhitespace,
              !first.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains),
              let lease = texts.acquire(), let text = lease.layer as? CATextLayer else { return [] }
        let fontSize = LetterStyle.fontSize * k
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        text.string = character
        text.fontSize = fontSize
        text.foregroundColor = color.cgColor
        text.bounds = CGRect(x: 0, y: 0, width: LetterStyle.boxWidth, height: fontSize * LetterStyle.heightPerPoint)
        CATransaction.commit()
        let start = CGPoint(x: x, y: TouchBarMetrics.midY)
        play(lease, [Track(keyPath: "position", from: NSValue(point: start),
                           to: NSValue(point: CGPoint(x: x, y: start.y + LetterStyle.rise))),
                     Track(keyPath: "opacity", from: 1, to: 0)],
             duration: LetterStyle.duration)
        return [lease]
    }

    private func spark(x: CGFloat, intensity k: CGFloat) -> [Lease] {
        let count = Int(CGFloat(EffectLimits.sparkParticles) * k)
        let start = CGPoint(x: x, y: TouchBarMetrics.midY)
        return (0..<count).compactMap { index in
            guard let lease = shapes.acquire() else { return nil }
            prepare(lease, size: SparkStyle.dotDiameter, x: x, fill: color)
            let angle = 2 * Double.pi * (Double(index) + Double.random(in: 0..<1)) / Double(count)
            let distance = SparkStyle.distance * k * .random(in: SparkStyle.minDistanceFraction...1)
            let end = CGPoint(x: x + distance * CGFloat(cos(angle)),
                              y: start.y + distance * SparkStyle.verticalSquash * CGFloat(sin(angle)))
            play(lease, [Track(keyPath: "position", from: NSValue(point: start), to: NSValue(point: end)),
                         Track(keyPath: "opacity", from: 1, to: 0),
                         Track(keyPath: "transform.scale", from: 1, to: SparkStyle.endScale)],
                 duration: SparkStyle.duration)
            return lease
        }
    }

    private func equalizer(x: CGFloat, intensity k: CGFloat) -> [Lease] {
        guard let lease = shapes.acquire(), let shape = lease.layer as? CAShapeLayer else { return [] }
        let height = TouchBarMetrics.height
        let width = EqualizerStyle.barWidth * k
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        shape.bounds = CGRect(x: 0, y: 0, width: width, height: height)
        shape.path = CGPath(rect: shape.bounds, transform: nil)
        shape.fillColor = color.cgColor
        shape.strokeColor = nil
        shape.anchorPoint = CGPoint(x: 0.5, y: 0)
        shape.position = CGPoint(x: x, y: 0)
        CATransaction.commit()
        let peak = CGFloat.random(in: min(1, EqualizerStyle.minHeightFraction * k)...1)
        play(lease, [Track(keyPath: "transform.scale.y", from: 0, to: peak, autoreverses: true)],
             duration: EqualizerStyle.duration)
        return [lease]
    }

    private func sweep(_ kind: Sweep, _ k: CGFloat) -> Lease? {
        guard let lease = gradients.acquire(), let gradient = lease.layer as? CAGradientLayer else { return nil }
        let clear = NSColor.clear.cgColor
        let (width, colors, duration, timing): (CGFloat, [CGColor], CFTimeInterval, CAMediaTimingFunctionName) = switch kind {
        case .wave: (SweepStyle.waveWidth,
                     [clear, color.withAlphaComponent(min(1, SweepStyle.waveAlpha * k)).cgColor, clear],
                     SweepStyle.waveDuration, .easeInEaseOut)
        case .radar: (SweepStyle.radarWidth,
                      [clear, color.withAlphaComponent(min(1, SweepStyle.radarAlpha * k)).cgColor],
                      SweepStyle.radarDuration, .linear)
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gradient.bounds = CGRect(x: 0, y: 0, width: width, height: TouchBarMetrics.height)
        gradient.colors = colors
        CATransaction.commit()
        let left = CGPoint(x: -width / 2, y: TouchBarMetrics.midY)
        let right = CGPoint(x: TouchBarMetrics.width + width / 2, y: TouchBarMetrics.midY)
        play(lease, [Track(keyPath: "position", from: NSValue(point: left), to: NSValue(point: right))],
             duration: duration, timing: timing)
        return lease
    }

    // MARK: Backspace: rewind the most recent effect

    private func rewindLastEffect() {
        for lease in lastEffect where lease.isActive {
            let reversed = lease.tracks.map { track -> Track in
                let current = lease.layer.presentation()?.value(forKeyPath: track.keyPath) ?? track.to
                // Opacity always heads to zero so the rewound effect vanishes as it shrinks.
                return Track(keyPath: track.keyPath, from: current, to: track.keyPath == "opacity" ? 0 : track.from)
            }
            lease.layer.removeAllAnimations()
            play(lease, reversed, duration: RewindStyle.duration)
        }
        lastEffect = []
    }

    // MARK: Holding a key

    private func scheduleHold(keyCode: Int, x: CGFloat, intensity k: CGFloat) {
        holdTimers[keyCode]?.cancel()
        let held = color
        let work = DispatchWorkItem { [weak self] in
            self?.color = held
            self?.startHold(keyCode: keyCode, x: x, intensity: k)
        }
        holdTimers[keyCode] = work
        DispatchQueue.main.asyncAfter(deadline: .now() + HoldStyle.threshold, execute: work)
    }

    private func startHold(keyCode: Int, x: CGFloat, intensity k: CGFloat) {
        holdTimers[keyCode] = nil
        guard let lease = shapes.acquire() else { return }
        prepare(lease, size: GlowStyle.haloRadius * 2 * k, x: x,
                fill: color.withAlphaComponent(min(1, GlowStyle.coreAlpha * k)))
        play(lease, [Track(keyPath: "opacity", from: 0, to: 1)], duration: GlowStyle.holdFadeIn, autoRelease: false)
        lease.release(after: HoldStyle.maxDuration)
        held[keyCode] = lease
    }

    private func endHold(keyCode: Int) {
        holdTimers.removeValue(forKey: keyCode)?.cancel()
        guard let lease = held.removeValue(forKey: keyCode), lease.isActive else { return }
        let current = lease.layer.presentation()?.opacity ?? 1
        lease.layer.removeAllAnimations()
        play(lease, [Track(keyPath: "opacity", from: current, to: 0)], duration: GlowStyle.duration)
    }

    // MARK: Helpers

    private func prepare(_ lease: Lease, size: CGFloat, x: CGFloat, fill: NSColor?, stroke: NSColor? = nil, lineWidth: CGFloat = 0) {
        guard let shape = lease.layer as? CAShapeLayer else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        shape.bounds = CGRect(x: 0, y: 0, width: size, height: size)
        shape.path = CGPath(ellipseIn: shape.bounds, transform: nil)
        shape.fillColor = fill?.cgColor
        shape.strokeColor = stroke?.cgColor
        shape.lineWidth = lineWidth
        shape.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        shape.position = CGPoint(x: x, y: TouchBarMetrics.midY)
        CATransaction.commit()
    }

    private func play(_ lease: Lease, _ tracks: [Track], duration: CFTimeInterval, delay: CFTimeInterval = 0,
                      timing: CAMediaTimingFunctionName = .easeOut, autoRelease: Bool = true) {
        let speed = CFTimeInterval(Preferences.shared.fadeSpeed)
        let duration = duration / speed, delay = delay / speed
        lease.tracks = tracks
        let group = CAAnimationGroup()
        group.animations = tracks.map { track in
            let animation = CABasicAnimation(keyPath: track.keyPath)
            animation.fromValue = track.from
            animation.toValue = track.to
            animation.autoreverses = track.autoreverses
            animation.duration = track.autoreverses ? duration / 2 : duration
            animation.timingFunction = CAMediaTimingFunction(name: timing)
            animation.fillMode = .both
            return animation
        }
        group.duration = duration
        group.beginTime = CACurrentMediaTime() + delay
        group.fillMode = .both
        group.isRemovedOnCompletion = false
        lease.layer.add(group, forKey: "effect")
        if autoRelease { lease.release(after: delay + duration) }
    }
}
