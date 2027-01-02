import SwiftUI
import Combine

extension AppDelegate {
    func observeOutsideClickDismissal() {
        notchViewModel.$notchModel
            .map { model in
                model.isLiveActivityExpanded || Self.isShortcutContent(id: model.temporaryNotificationContent?.id)
            }
            .removeDuplicates()
            .sink { [weak self] isEnabled in
                guard let self else { return }

                if isEnabled {
                    startOutsideClickMonitoring()
                } else {
                    stopOutsideClickMonitoring()
                }
            }
            .store(in: &cancellables)
    }

    func startOutsideClickMonitoring() {
        expansionTime = Date()

        if localClickMonitor == nil {
            localClickMonitor = NSEvent.addLocalMonitorForEvents(
                matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
            ) { [weak self] event in
                let sourceWindow = event.window
                let screenLocation =
                    sourceWindow?.convertPoint(toScreen: event.locationInWindow) ??
                    NSEvent.mouseLocation

                Task { @MainActor [weak self] in
                    self?.handleLocalClick(from: sourceWindow, atScreenLocation: screenLocation)
                }

                return event
            }
        }

        globalClickMonitor.start { [weak self] _ in
            let screenLocation = NSEvent.mouseLocation
            Task { @MainActor [weak self] in
                self?.handleGlobalClick(atScreenLocation: screenLocation)
            }
        }
    }

    func stopOutsideClickMonitoring() {
        if let localClickMonitor {
            NSEvent.removeMonitor(localClickMonitor)
        }

        localClickMonitor = nil
        globalClickMonitor.stop()
    }

    @MainActor
    func handleLocalClick(from _: NSWindow?, atScreenLocation screenLocation: NSPoint) {
        guard shouldHandleOutsideClick else { return }
        guard let activeNotchScreenRect else {
            notchViewModel.handleOutsideClick()
            return
        }

        guard !activeNotchScreenRect.contains(screenLocation) else { return }
        notchViewModel.handleOutsideClick()
    }

    @MainActor
    func handleGlobalClick(atScreenLocation screenLocation: NSPoint) {
        guard shouldHandleOutsideClick else { return }
        guard let activeNotchScreenRect else {
            notchViewModel.handleOutsideClick()
            return
        }

        guard !activeNotchScreenRect.contains(screenLocation) else { return }
        notchViewModel.handleOutsideClick()
    }

    @MainActor
    var shouldHandleOutsideClick: Bool {
        let isShortcutVisible = Self.isShortcutContent(id: notchViewModel.notchModel.temporaryNotificationContent?.id)
        guard notchViewModel.notchModel.isLiveActivityExpanded || isShortcutVisible else { return false }
        guard Date().timeIntervalSince(expansionTime) > 0.15 else { return false }
        return true
    }

    private static func isShortcutContent(id: String?) -> Bool {
        id == NotchContentRegistry.Media.localTimerSetup.id ||
        id == VpnShortcutNotchContent.contentID
    }

    @MainActor
    var activeNotchScreenRect: CGRect? {
        guard let window else { return nil }

        let notchSize = notchViewModel.notchModel.size
        guard notchSize.width > 0, notchSize.height > 0 else { return nil }

        let height = notchSize.height
        let width = notchSize.width
        let originX = floor(window.frame.midX - notchSize.width / 2)

        let origin = CGPoint(
            x: originX,
            y: window.frame.maxY - height
        )

        return CGRect(origin: origin, size: CGSize(width: width, height: height)).insetBy(dx: -12, dy: -8)
    }
}
