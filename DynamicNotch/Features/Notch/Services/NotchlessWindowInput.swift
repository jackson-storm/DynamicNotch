import ApplicationServices
import Combine
import CoreGraphics

/// Window observation can outlive a drag. The ability to modify mouse events must not.
@MainActor
final class NotchlessWindowInput {
    private let isTrusted: () -> Bool
    private let canPostEvents: () -> Bool
    private let isButtonDown: () -> Bool
    private var observation: AnyCancellable?
    private var dragTap: AnyCancellable?

    var isObserving: Bool { observation != nil }
    var isDragging: Bool { dragTap != nil }

    init(
        isTrusted: @escaping () -> Bool = AXIsProcessTrusted,
        canPostEvents: @escaping () -> Bool = CGPreflightPostEventAccess,
        isButtonDown: @escaping () -> Bool = { CGEventSource.buttonState(.combinedSessionState, button: .left) }
    ) {
        self.isTrusted = isTrusted
        self.canPostEvents = canPostEvents
        self.isButtonDown = isButtonDown
    }

    func refresh(observe: () -> AnyCancellable?) {
        guard isTrusted() else {
            stop()
            return
        }
        if !isObserving {
            observation = observe()
        }
        // A global monitor can miss mouse-up if the receiving app changes.
        if isDragging && (!canPostEvents() || !isButtonDown()) {
            endDrag()
        }
    }

    func beginDrag(install: (CGEventMask) -> AnyCancellable?) -> Bool {
        endDrag()
        guard isObserving else { return false }
        guard isTrusted() else {
            stop()
            return false
        }
        // Hit testing may finish after a short click has already ended.
        guard canPostEvents(), isButtonDown() else { return false }

        // Only a drag needs its location clamped. Never filter button presses or releases.
        dragTap = install(CGEventMask(1) << CGEventType.leftMouseDragged.rawValue)
        return isDragging
    }

    func endDrag() {
        dragTap = nil
    }

    func stop() {
        endDrag()
        observation = nil
    }
}
