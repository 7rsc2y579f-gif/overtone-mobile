import SwiftUI

/// Um arrasto que só começa se a direção servir. Quando começa, o botão que estava debaixo do dedo é solto sem disparar.
struct Arrasto: UIGestureRecognizerRepresentable {
    /// Onde o dedo encostou e pra onde vai.
    let pode: @MainActor (CGPoint, CGPoint) -> Bool
    let anda: @MainActor (CGPoint) -> Void
    /// Quanto andou e com que velocidade. Sem nada, o iOS interrompeu.
    let solta: @MainActor ((CGPoint, CGPoint)?) -> Void
    func makeCoordinator(converter: CoordinateSpaceConverter) -> Juiz { Juiz() }
    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer { let g = UIPanGestureRecognizer(); g.maximumNumberOfTouches = 1; g.delegate = context.coordinator; context.coordinator.pode = pode; return g }
    func updateUIGestureRecognizer(_ g: UIPanGestureRecognizer, context: Context) { context.coordinator.pode = pode }
    func handleUIGestureRecognizerAction(_ g: UIPanGestureRecognizer, context: Context) {
        switch g.state {
        case .began, .changed: anda(g.translation(in: nil))
        case .ended: solta((g.translation(in: nil), g.velocity(in: nil)))
        case .cancelled, .failed: solta(nil)
        default: break
        }
    }
    @MainActor final class Juiz: NSObject, UIGestureRecognizerDelegate {
        var pode: @MainActor (CGPoint, CGPoint) -> Bool = { _, _ in false }
        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            guard let g = g as? UIPanGestureRecognizer else { return false }
            let l = g.location(in: nil), t = g.translation(in: nil), v = g.velocity(in: nil)
            return pode(CGPoint(x: l.x - t.x, y: l.y - t.y), abs(v.x) + abs(v.y) > 1 ? v : t)
        }
    }
}
