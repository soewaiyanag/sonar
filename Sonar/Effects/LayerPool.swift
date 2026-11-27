import QuartzCore

/// Fixed set of pre-built ring layers, so keystrokes never allocate layers.
final class LayerPool {
    private var free: [CAShapeLayer] = []

    init(capacity: Int, parent: CALayer, configure: (CAShapeLayer) -> Void) {
        for _ in 0..<capacity {
            let layer = CAShapeLayer()
            configure(layer)
            layer.isHidden = true
            parent.addSublayer(layer)
            free.append(layer)
        }
    }

    func acquire() -> CAShapeLayer? {
        guard let layer = free.popLast() else { return nil }
        layer.isHidden = false
        return layer
    }

    func release(_ layer: CAShapeLayer) {
        layer.removeAllAnimations()
        layer.isHidden = true
        free.append(layer)
    }
}
