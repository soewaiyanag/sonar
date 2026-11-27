import AppKit

enum TouchBarMetrics {
    static let width: CGFloat = 1085
    static let height: CGFloat = 30
}

enum PingStyle {
    static let ringRadius: CGFloat = 60
    static let ringLineWidth: CGFloat = 1.5
    static let startScale: CGFloat = 0.05
    static let duration: CFTimeInterval = 0.7
    static let echoDelay: CFTimeInterval = 0.15
    static let echoOpacity: Float = 0.4
    static let color = NSColor(red: 0.15, green: 1.0, blue: 0.45, alpha: 1)
}

enum EffectLimits {
    static let maxRingLayers = 32
}

/// Draws effects with Core Animation only. Nothing runs between keystrokes: no timer, no display link.
final class EffectView: NSView {
    private lazy var pool = LayerPool(capacity: EffectLimits.maxRingLayers, parent: layer!) { ring in
        let diameter = PingStyle.ringRadius * 2
        ring.bounds = CGRect(x: 0, y: 0, width: diameter, height: diameter)
        ring.path = CGPath(ellipseIn: ring.bounds, transform: nil)
        ring.fillColor = nil
        ring.lineWidth = PingStyle.ringLineWidth
        ring.contentsScale = 2
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: TouchBarMetrics.width, height: TouchBarMetrics.height)
    }

    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: TouchBarMetrics.width, height: TouchBarMetrics.height))
        wantsLayer = true
        layer?.masksToBounds = true
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func ping(atFraction fraction: Double) {
        let x = CGFloat(fraction) * TouchBarMetrics.width
        ring(x: x, delay: 0, opacity: 1)
        ring(x: x, delay: PingStyle.echoDelay, opacity: PingStyle.echoOpacity)
    }

    private func ring(x: CGFloat, delay: CFTimeInterval, opacity: Float) {
        guard let ring = pool.acquire() else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        ring.position = CGPoint(x: x, y: TouchBarMetrics.height / 2)
        ring.strokeColor = PingStyle.color.cgColor
        CATransaction.commit()

        let grow = CABasicAnimation(keyPath: "transform.scale")
        grow.fromValue = PingStyle.startScale
        grow.toValue = 1
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = opacity
        fade.toValue = 0
        let group = CAAnimationGroup()
        group.animations = [grow, fade]
        group.duration = PingStyle.duration
        group.beginTime = CACurrentMediaTime() + delay
        group.timingFunction = CAMediaTimingFunction(name: .easeOut)
        group.fillMode = .both
        group.isRemovedOnCompletion = false
        ring.add(group, forKey: "ping")

        // A one-shot timer per ring instead of a completion block: it still fires if the bar is off screen.
        DispatchQueue.main.asyncAfter(deadline: .now() + delay + PingStyle.duration) { [pool] in
            pool.release(ring)
        }
    }
}
