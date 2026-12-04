import SwiftUI
import UIKit
struct TwoFingerExit: UIViewRepresentable {
    var action: () -> Void
    func makeCoordinator() -> Coordinator { Coordinator(action) }
    func makeUIView(context: Context) -> UIView { let v = UIView(); v.isUserInteractionEnabled = false; return v }
    func updateUIView(_ uiView: UIView,context: Context) { context.coordinator.action = action; DispatchQueue.main.async { [weak uiView, weak coordinator = context.coordinator] in guard let window = uiView?.window, let coordinator, coordinator.recognizer == nil else { return }; let r = UISwipeGestureRecognizer(target: coordinator,action: #selector(Coordinator.exit)); r.direction = .down; r.numberOfTouchesRequired = 2; r.cancelsTouchesInView = false; window.addGestureRecognizer(r); coordinator.recognizer = r } }
    static func dismantleUIView(_ uiView: UIView,coordinator: Coordinator) { if let r = coordinator.recognizer { r.view?.removeGestureRecognizer(r) } }
    final class Coordinator: NSObject { var action: () -> Void; weak var recognizer: UISwipeGestureRecognizer?; init(_ action: @escaping () -> Void) { self.action = action }; @objc func exit() { action() } }
}
