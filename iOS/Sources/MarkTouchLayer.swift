import SwiftUI
import UIKit

/// Sits on top of the picture and sorts the fingers: one finger draws or moves marks, two fingers pinch (zoom) and pan.
struct MarkTouchLayer: UIViewRepresentable {
    var onBegan: (CGPoint) -> Void
    var onMoved: (CGPoint) -> Void
    var onEnded: (CGPoint) -> Void
    var onCancelled: () -> Void
    /// Scale change since the last call, and where between the two fingers it happens.
    var onPinch: (CGFloat, CGPoint) -> Void
    /// Movement of the two fingers since the last call.
    var onPan: (CGSize) -> Void

    func makeUIView(context: Context) -> TouchView {
        let v = TouchView()
        v.backgroundColor = .clear
        v.isMultipleTouchEnabled = true
        let pinch = UIPinchGestureRecognizer(target: v, action: #selector(TouchView.pinched(_:)))
        let pan = UIPanGestureRecognizer(target: v, action: #selector(TouchView.panned(_:)))
        pan.minimumNumberOfTouches = 2
        pan.maximumNumberOfTouches = 2
        pinch.delegate = v; pan.delegate = v
        v.addGestureRecognizer(pinch); v.addGestureRecognizer(pan)
        return v
    }

    func updateUIView(_ v: TouchView, context: Context) {
        v.onBegan = onBegan; v.onMoved = onMoved; v.onEnded = onEnded; v.onCancelled = onCancelled
        v.onPinch = onPinch; v.onPan = onPan
    }

    final class TouchView: UIView, UIGestureRecognizerDelegate {
        var onBegan: (CGPoint) -> Void = { _ in }
        var onMoved: (CGPoint) -> Void = { _ in }
        var onEnded: (CGPoint) -> Void = { _ in }
        var onCancelled: () -> Void = {}
        var onPinch: (CGFloat, CGPoint) -> Void = { _, _ in }
        var onPan: (CGSize) -> Void = { _ in }
        private var tracking: UITouch?

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            if tracking == nil, (event?.allTouches?.count ?? 1) == 1, let t = touches.first {
                tracking = t
                onBegan(t.location(in: self))
            } else { cancelTracking() }
        }
        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            if let t = tracking, touches.contains(t) { onMoved(t.location(in: self)) }
        }
        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            if let t = tracking, touches.contains(t) { tracking = nil; onEnded(t.location(in: self)) }
        }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { cancelTracking() }

        /// A second finger or a recognised pinch: the one-finger mark is dropped.
        private func cancelTracking() {
            if tracking != nil { tracking = nil; onCancelled() }
        }

        @objc func pinched(_ g: UIPinchGestureRecognizer) {
            guard g.state == .began || g.state == .changed else { return }
            cancelTracking()
            onPinch(g.scale, g.location(in: self))
            g.scale = 1
        }
        @objc func panned(_ g: UIPanGestureRecognizer) {
            guard g.state == .began || g.state == .changed else { return }
            cancelTracking()
            let t = g.translation(in: self)
            onPan(CGSize(width: t.x, height: t.y))
            g.setTranslation(.zero, in: self)
        }
        func gestureRecognizer(_ a: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith b: UIGestureRecognizer) -> Bool { true }
    }
}
