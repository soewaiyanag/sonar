import QuartzCore

struct Track {
    let keyPath: String
    let from: Any
    let to: Any
    var autoreverses = false
    var timing: CAMediaTimingFunction?
}

/// One pooled layer on loan to an effect. `tracks` remember what was animated so Backspace can rewind it.
final class Lease {
    let layer: CALayer
    var tracks: [Track] = []
    fileprivate(set) var isActive = false
    fileprivate unowned let pool: LayerPool
    private var pending: DispatchWorkItem?

    fileprivate init(layer: CALayer, pool: LayerPool) {
        self.layer = layer
        self.pool = pool
    }

    /// One-shot timer per effect (not a render loop); replacing it cancels the previous one.
    func release(after delay: TimeInterval) {
        pending?.cancel()
        let work = DispatchWorkItem { [self] in release() }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    func release() {
        pending?.cancel()
        pending = nil
        guard isActive else { return }
        pool.recycle(self)
    }
}

/// Fixed set of pre-built layers, so keystrokes never allocate layers. Exhausted pool = effect skipped.
final class LayerPool {
    private var free: [Lease] = []

    init(capacity: Int, parent: CALayer, make: () -> CALayer) {
        for _ in 0..<capacity {
            let layer = make()
            layer.isHidden = true
            parent.addSublayer(layer)
            free.append(Lease(layer: layer, pool: self))
        }
    }

    func acquire() -> Lease? {
        guard let lease = free.popLast() else { return nil }
        lease.isActive = true
        lease.layer.isHidden = false
        return lease
    }

    fileprivate func recycle(_ lease: Lease) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        lease.layer.removeAllAnimations()
        lease.layer.isHidden = true
        lease.layer.opacity = 1
        lease.layer.transform = CATransform3DIdentity
        CATransaction.commit()
        lease.tracks = []
        lease.isActive = false
        free.append(lease)
    }
}
