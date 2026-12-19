//
//  NotchlessWindowConstrainer.swift
//  DynamicNotch
//

internal import AppKit
import ApplicationServices
import Combine
import CoreGraphics
import QuartzCore

private let axObserverCallback: AXObserverCallback = { observer, element, notification, refcon in
    guard let refcon else { return }
    let constrainer = Unmanaged<NotchlessWindowConstrainer>.fromOpaque(refcon).takeUnretainedValue()
    if Thread.isMainThread {
        MainActor.assumeIsolated {
            constrainer.handleAXNotification(element: element, notification: notification as String)
        }
    } else {
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                constrainer.handleAXNotification(element: element, notification: notification as String)
            }
        }
    }
}

private let dragEventTapCallback: CGEventTapCallBack = { _, type, event, refcon in
    if let refcon, Thread.isMainThread {
        let constrainer = Unmanaged<NotchlessWindowConstrainer>.fromOpaque(refcon).takeUnretainedValue()
        MainActor.assumeIsolated {
            constrainer.handleMouseEvent(type: type, event: event)
        }
    }
    return Unmanaged.passUnretained(event)
}

private struct AXWindowKey: Hashable {
    let element: AXUIElement

    static func == (lhs: AXWindowKey, rhs: AXWindowKey) -> Bool {
        CFEqual(lhs.element, rhs.element)
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(CFHash(element))
    }
}

private struct ActiveWindowDragSession {
    let window: AXUIElement
    let clickOffsetY: CGFloat
    let isResizeTop: Bool
    let canSnap: Bool
    let initialSize: CGSize
    let initialMouseDownLoc: CGPoint
    let restorableSize: CGSize?
    var hasRestoredSnap: Bool = false
    var isPushingAgainstTopSnap: Bool = false
    var targetSnapScreen: NSScreen?
}

enum NotchlessWindowMargin {
    /// The margin keeps windows clear of the Dynamic Island. It applies only on the display that shows the island and
    /// only when that display has no notch. With a notch, the island sits inside the notch and does not cover a window.
    nonisolated static func applies(
        toDisplay displayID: CGDirectDisplayID?,
        islandDisplayID: CGDirectDisplayID?,
        islandDisplayHasNotch: Bool
    ) -> Bool {
        guard let displayID, let islandDisplayID else { return false }
        return displayID == islandDisplayID && !islandDisplayHasNotch
    }
}

@MainActor
final class NotchlessWindowConstrainer {
    private let settings: ApplicationSettingsStore
    private let snapPreviewManager = WindowSnapPreviewManager()
    private var preSnapSizes: [AXWindowKey: CGSize] = [:]
    private var observers: [pid_t: AXObserver] = [:]
    private var runLoopSources: [pid_t: CFRunLoopSource] = [:]
    private let input = NotchlessWindowInput()
    private var activeDragSession: ActiveWindowDragSession?
    private let systemWideElement = AXUIElementCreateSystemWide()

    private var cancellables = Set<AnyCancellable>()
    private var permissionTimer: AnyCancellable?
    private var isApplyingConstraint = false
    private var isRunning = false
    private var islandDisplay: (id: CGDirectDisplayID?, hasNotch: Bool)?
    private var windowAnimationTimer: DispatchSourceTimer?

    init(settings: ApplicationSettingsStore) {
        self.settings = settings
    }

    func start() {
        guard !isRunning else { return }
        isRunning = true
        islandDisplay = nil

        bindSettings()
        setupWorkspaceNotifications()
        updateMonitoring()
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        cancellables.removeAll()
        updateMonitoring()
    }

    private func updateMonitoring() {
        let shouldMonitor = isRunning && settings.isNotchlessWindowMarginEnabled && needsWindowMargin
        guard shouldMonitor else {
            permissionTimer = nil
            input.stop()
            return
        }

        // Permission can change while the app is in the background, even if
        // macOS stops delivering events to the existing tap altogether.
        if permissionTimer == nil {
            permissionTimer = Timer.publish(every: 3, tolerance: 0.5, on: .main, in: .common)
                .autoconnect()
                .sink { [weak self] _ in self?.refreshAccess() }
        }
        refreshAccess()
    }

    private func refreshAccess() {
        guard permissionTimer != nil else { return }
        input.refresh(observe: startObservingWindows)
        if activeDragSession != nil && !input.isDragging {
            cancelDrag()
        }
    }

    private func startObservingWindows() -> AnyCancellable? {
        // Button events are observations only. An active filter on down/up can
        // block clicks system-wide when Device Control is revoked mid-session.
        let buttons: NSEvent.EventTypeMask = [.leftMouseDown, .leftMouseUp]
        let monitor = NSEvent.addGlobalMonitorForEvents(matching: buttons) { [weak self] event in
            guard let self, self.input.isObserving else { return }
            guard let cgEvent = event.cgEvent else {
                self.cancelDrag()
                return
            }
            self.handleMouseEvent(type: cgEvent.type, event: cgEvent)
            if event.type == .leftMouseUp {
                self.constrainFrontmostWindow()
            }
        }
        guard let monitor else { return nil }

        registerAllRunningApplications()
        constrainAllVisibleWindows()
        return AnyCancellable { [weak self] in
            NSEvent.removeMonitor(monitor)
            self?.cancelDrag()
            self?.unregisterAllApplications()
        }
    }

    // MARK: - Bindings & Notifications

    private func bindSettings() {
        settings.$isNotchlessWindowMarginEnabled
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] _ in self?.updateMonitoring() }
            .store(in: &cancellables)

        settings.$notchlessWindowMarginOffset
            .removeDuplicates()
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self, self.input.isObserving else { return }
                self.constrainAllVisibleWindows()
            }
            .store(in: &cancellables)

        Publishers.CombineLatest3(
            settings.$displayLocation,
            settings.$preferredDisplayUUID,
            settings.$isDisplayAutoSwitchEnabled
        )
        .dropFirst()
        .receive(on: RunLoop.main)
        .sink { [weak self] _ in self?.displayDidChange() }
        .store(in: &cancellables)
    }

    private func displayDidChange() {
        islandDisplay = nil
        cancelDrag()
        let wasObserving = input.isObserving
        updateMonitoring()
        if wasObserving && input.isObserving {
            constrainAllVisibleWindows()
        }
    }

    private func setupWorkspaceNotifications() {
        NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didLaunchApplicationNotification)
            .compactMap { $0.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication }
            .receive(on: RunLoop.main)
            .sink { [weak self] app in
                guard let self, self.input.isObserving else { return }
                self.registerApp(app)
            }
            .store(in: &cancellables)

        NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didTerminateApplicationNotification)
            .compactMap { $0.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication }
            .receive(on: RunLoop.main)
            .sink { [weak self] app in
                self?.unregisterApp(pid: app.processIdentifier)
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.displayDidChange() }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.refreshAccess() }
            .store(in: &cancellables)
    }

    // MARK: - Real-Time Mouse Event Tap

    private func installDragTap(mask: CGEventMask) -> AnyCancellable? {
        guard let tap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: dragEventTapCallback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return nil }

        guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0) else {
            CFMachPortInvalidate(tap)
            return nil
        }

        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        return AnyCancellable {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
    }

    private func cancelDrag() {
        input.endDrag()
        activeDragSession = nil
        cancelWindowAnimation()
        snapPreviewManager.hideImmediately()
    }

    fileprivate func handleMouseEvent(type: CGEventType, event: CGEvent) {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            // Never re-enable a stale filter. A new drag must pass a fresh permission check.
            cancelDrag()
            refreshAccess()

        case .leftMouseDown:
            cancelDrag()
            let loc = event.location

            var elementRef: AXUIElement?
            let result = AXUIElementCopyElementAtPosition(systemWideElement, Float(loc.x), Float(loc.y), &elementRef)
            if result == .apiDisabled { input.stop() }
            guard result == .success, let element = elementRef else { return }

            var roleRef: CFTypeRef?
            AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &roleRef)
            let role = roleRef as? String

            if role == "AXTextField" || role == "AXTextArea" {
                return
            }

            var windowRef: CFTypeRef?
            let windowElement: AXUIElement
            if AXUIElementCopyAttributeValue(element, kAXWindowAttribute as CFString, &windowRef) == .success,
               let win = windowRef {
                windowElement = (win as! AXUIElement)
            } else if role == (kAXWindowRole as String) {
                windowElement = element
            } else {
                return
            }

            var pid: pid_t = 0
            AXUIElementGetPid(windowElement, &pid)
            guard pid != ProcessInfo.processInfo.processIdentifier else {
                return
            }

            var subroleRef: CFTypeRef?
            AXUIElementCopyAttributeValue(windowElement, kAXSubroleAttribute as CFString, &subroleRef)
            if let subrole = subroleRef as? String,
               subrole == "AXSystemDialog" || subrole == "AXFloatingWindow" || subrole == "AXUnknown" {
                return
            }

            var posRef: CFTypeRef?
            var sizeRef: CFTypeRef?
            guard AXUIElementCopyAttributeValue(windowElement, kAXPositionAttribute as CFString, &posRef) == .success,
                  AXUIElementCopyAttributeValue(windowElement, kAXSizeAttribute as CFString, &sizeRef) == .success,
                  let posVal = posRef, let sizeVal = sizeRef else {
                return
            }

            var pos = CGPoint.zero
            var size = CGSize.zero
            guard AXValueGetValue(posVal as! AXValue, .cgPoint, &pos),
                  AXValueGetValue(sizeVal as! AXValue, .cgSize, &size),
                  size.width >= 100, size.height >= 100 else {
                return
            }

            let relX = loc.x - pos.x
            let relY = loc.y - pos.y

            guard relX >= -10 && relX <= size.width + 10 else {
                return
            }

            let windowKey = AXWindowKey(element: windowElement)
            var restorableSize: CGSize? = nil
            if let savedSize = preSnapSizes[windowKey] {
                let currentScreen = screen(forAxPoint: loc)
                if let currentScreen {
                    let extraOffset = windowMarginOffset
                    let snappedWidth = currentScreen.visibleFrame.width
                    let snappedHeight = max(100, currentScreen.visibleFrame.height - extraOffset)
                    if abs(size.width - snappedWidth) < 25 && abs(size.height - snappedHeight) < 25 {
                        restorableSize = savedSize
                    } else {
                        preSnapSizes.removeValue(forKey: windowKey)
                    }
                }
            }

            var isSizeSettable: DarwinBoolean = false
            let isSettable = AXUIElementIsAttributeSettable(windowElement, kAXSizeAttribute as CFString, &isSizeSettable) == .success && isSizeSettable.boolValue
            let canSnap = isSettable || size.width >= 150

            if relY >= -4 && relY <= 3 {
                activeDragSession = ActiveWindowDragSession(
                    window: windowElement,
                    clickOffsetY: 0,
                    isResizeTop: true,
                    canSnap: false,
                    initialSize: size,
                    initialMouseDownLoc: loc,
                    restorableSize: nil
                )
            } else if relY > 3 && relY <= max(80, min(120, size.height * 0.35)) {
                activeDragSession = ActiveWindowDragSession(
                    window: windowElement,
                    clickOffsetY: relY,
                    isResizeTop: false,
                    canSnap: canSnap,
                    initialSize: size,
                    initialMouseDownLoc: loc,
                    restorableSize: restorableSize
                )
            }

            if activeDragSession != nil && !input.beginDrag(install: installDragTap) {
                activeDragSession = nil
            }

        case .leftMouseDragged:
            guard input.isDragging, var drag = activeDragSession else { break }
            let loc = event.location

            if let restorable = drag.restorableSize, !drag.hasRestoredSnap {
                let moveDown = loc.y - drag.initialMouseDownLoc.y
                let moveDist = hypot(loc.x - drag.initialMouseDownLoc.x, loc.y - drag.initialMouseDownLoc.y)
                if moveDown >= 6 || moveDist >= 12 {
                    drag.hasRestoredSnap = true
                    activeDragSession = drag
                    preSnapSizes.removeValue(forKey: AXWindowKey(element: drag.window))
                    restoreWindowSize(window: drag.window, targetSize: restorable, cursorLoc: loc, initialClickOffsetY: drag.clickOffsetY)
                }
            }

            let currentScreen = screen(forAxPoint: loc)

            if let currentScreen, constrains(currentScreen) {
                let topLimit = minAllowedTopY(for: currentScreen)
                let minMouseY = topLimit + (drag.isResizeTop ? 0 : drag.clickOffsetY)

                if loc.y < minMouseY {
                    var clamped = loc
                    clamped.y = minMouseY
                    event.location = clamped

                    if !drag.isResizeTop && drag.canSnap {
                        // Only show snap preview if the window is actually moving
                        // (not a file drag or text selection).
                        let isWindowMoving: Bool = {
                            var curPosRef: CFTypeRef?
                            guard AXUIElementCopyAttributeValue(drag.window, kAXPositionAttribute as CFString, &curPosRef) == .success,
                                  let posVal = curPosRef else { return false }
                            var curPos = CGPoint.zero
                            AXValueGetValue(posVal as! AXValue, .cgPoint, &curPos)
                            let expectedY = clamped.y - drag.clickOffsetY
                            return abs(curPos.y - expectedY) < 10
                        }()

                        guard isWindowMoving else {
                            if drag.isPushingAgainstTopSnap {
                                drag.isPushingAgainstTopSnap = false
                                drag.targetSnapScreen = nil
                                activeDragSession = drag
                                snapPreviewManager.hide()
                            }
                            break
                        }

                        let screenRect = axScreenRect(for: currentScreen)
                        let sideMargin: CGFloat = 35
                        let isNearSideEdge = loc.x <= screenRect.minX + sideMargin || loc.x >= screenRect.maxX - sideMargin
                        let pushDistance = minMouseY - loc.y
                        let snapTriggerThreshold: CGFloat = 4

                        if !drag.isPushingAgainstTopSnap {
                            if pushDistance >= snapTriggerThreshold && !isNearSideEdge {
                                drag.isPushingAgainstTopSnap = true
                                drag.targetSnapScreen = currentScreen
                                activeDragSession = drag
                                let targetFrame = snapTargetFrame(for: currentScreen)
                                snapPreviewManager.show(targetFrame: targetFrame)
                            }
                        } else {
                            if pushDistance < 1.5 || isNearSideEdge {
                                drag.isPushingAgainstTopSnap = false
                                drag.targetSnapScreen = nil
                                activeDragSession = drag
                                snapPreviewManager.hide()
                            } else if drag.targetSnapScreen !== currentScreen {
                                drag.targetSnapScreen = currentScreen
                                activeDragSession = drag
                                let targetFrame = snapTargetFrame(for: currentScreen)
                                snapPreviewManager.show(targetFrame: targetFrame)
                            }
                        }
                    }
                } else {
                    if drag.isPushingAgainstTopSnap {
                        drag.isPushingAgainstTopSnap = false
                        drag.targetSnapScreen = nil
                        activeDragSession = drag
                        snapPreviewManager.hide()
                    }
                }
            } else {
                if drag.isPushingAgainstTopSnap {
                    drag.isPushingAgainstTopSnap = false
                    drag.targetSnapScreen = nil
                    activeDragSession = drag
                    snapPreviewManager.hide()
                }
            }

        case .leftMouseUp:
            input.endDrag()
            if let drag = activeDragSession {
                if drag.isPushingAgainstTopSnap, let snapScreen = drag.targetSnapScreen {
                    snapPreviewManager.hideImmediately()
                    let preSnapSize = drag.restorableSize ?? drag.initialSize
                    applyWindowSnap(window: drag.window, on: snapScreen, preSnapSize: preSnapSize)
                } else {
                    snapPreviewManager.hideImmediately()
                    if drag.hasRestoredSnap, let restorable = drag.restorableSize {
                        finalizeRestoredWindow(window: drag.window, targetSize: restorable, cursorLoc: event.location, clickOffsetY: drag.clickOffsetY)
                    } else {
                        constrainWindow(drag.window)
                    }
                }
                activeDragSession = nil
            }

        default:
            break
        }
    }

    // MARK: - App Registration

    private func registerAllRunningApplications() {
        let myPid = ProcessInfo.processInfo.processIdentifier
        for app in NSWorkspace.shared.runningApplications {
            guard app.activationPolicy == .regular, app.processIdentifier != myPid else { continue }
            registerApp(app)
        }
    }

    private func registerApp(_ app: NSRunningApplication) {
        let pid = app.processIdentifier
        guard pid != ProcessInfo.processInfo.processIdentifier,
              app.activationPolicy == .regular,
              observers[pid] == nil else { return }

        var observer: AXObserver?
        let err = AXObserverCreate(pid, axObserverCallback, &observer)
        guard err == .success, let observer else { return }

        let appElement = AXUIElementCreateApplication(pid)
        let selfPtr = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())

        _ = AXObserverAddNotification(observer, appElement, kAXWindowMovedNotification as CFString, selfPtr)
        _ = AXObserverAddNotification(observer, appElement, kAXWindowResizedNotification as CFString, selfPtr)
        _ = AXObserverAddNotification(observer, appElement, kAXWindowCreatedNotification as CFString, selfPtr)
        _ = AXObserverAddNotification(observer, appElement, kAXFocusedWindowChangedNotification as CFString, selfPtr)

        let source = AXObserverGetRunLoopSource(observer)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)

        observers[pid] = observer
        runLoopSources[pid] = source
    }

    private func unregisterApp(pid: pid_t) {
        if let source = runLoopSources.removeValue(forKey: pid) {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        observers.removeValue(forKey: pid)
        preSnapSizes = preSnapSizes.filter { key, _ in
            var p: pid_t = 0
            return AXUIElementGetPid(key.element, &p) == .success && p != pid
        }
    }

    private func unregisterAllApplications() {
        for (_, source) in runLoopSources {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        runLoopSources.removeAll()
        observers.removeAll()
        preSnapSizes.removeAll()
    }

    // MARK: - Window Constraining

    func handleAXNotification(element: AXUIElement, notification: String) {
        guard input.isObserving else { return }

        var roleRef: CFTypeRef?
        AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &roleRef)
        let role = roleRef as? String

        if role == (kAXWindowRole as String) {
            constrainWindow(element)
        } else {
            var focusedWindowRef: CFTypeRef?
            if AXUIElementCopyAttributeValue(element, kAXFocusedWindowAttribute as CFString, &focusedWindowRef) == .success,
               let focusedWindow = focusedWindowRef {
                constrainWindow(focusedWindow as! AXUIElement)
            }
        }
    }

    func constrainFrontmostWindow() {
        guard input.isObserving,
              let frontmost = NSWorkspace.shared.frontmostApplication,
              frontmost.activationPolicy == .regular,
              frontmost.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }

        let appElement = AXUIElementCreateApplication(frontmost.processIdentifier)
        var focusedWindowRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, &focusedWindowRef) == .success,
           let focusedWindow = focusedWindowRef {
            constrainWindow(focusedWindow as! AXUIElement)
        }
    }

    func constrainAllVisibleWindows() {
        guard settings.isNotchlessWindowMarginEnabled else { return }
        let myPid = ProcessInfo.processInfo.processIdentifier

        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular && app.processIdentifier != myPid {
            let appElement = AXUIElementCreateApplication(app.processIdentifier)
            var windowsRef: CFTypeRef?
            guard AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windowsRef) == .success,
                  let windows = windowsRef as? [AXUIElement] else { continue }

            for window in windows {
                constrainWindow(window)
            }
        }
    }

    private func constrainWindow(_ windowElement: AXUIElement) {
        guard !isApplyingConstraint else { return }

        var roleRef: CFTypeRef?
        AXUIElementCopyAttributeValue(windowElement, kAXRoleAttribute as CFString, &roleRef)
        guard (roleRef as? String) == (kAXWindowRole as String) else { return }

        var subroleRef: CFTypeRef?
        AXUIElementCopyAttributeValue(windowElement, kAXSubroleAttribute as CFString, &subroleRef)
        if let subrole = subroleRef as? String {
            if subrole == "AXSystemDialog" || subrole == "AXFloatingWindow" || subrole == "AXUnknown" {
                return
            }
        }

        var minRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(windowElement, kAXMinimizedAttribute as CFString, &minRef) == .success,
           let isMinimized = minRef as? Bool, isMinimized {
            return
        }

        var fullRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(windowElement, "AXFullScreen" as CFString, &fullRef) == .success,
           let isFullScreen = fullRef as? Bool, isFullScreen {
            return
        }

        var posRef: CFTypeRef?
        var sizeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(windowElement, kAXPositionAttribute as CFString, &posRef) == .success,
              AXUIElementCopyAttributeValue(windowElement, kAXSizeAttribute as CFString, &sizeRef) == .success,
              let posVal = posRef, let sizeVal = sizeRef else {
            return
        }

        var position = CGPoint.zero
        var size = CGSize.zero
        guard AXValueGetValue(posVal as! AXValue, .cgPoint, &position),
              AXValueGetValue(sizeVal as! AXValue, .cgSize, &size) else {
            return
        }

        guard size.width >= 100, size.height >= 100 else { return }

        let probeX = position.x + max(20, min(size.width / 2, size.width - 20))
        let probeY = position.y + 10
        let probePoint = CGPoint(x: probeX, y: probeY)

        let targetScreen = NSScreen.screens.first { axScreenRect(for: $0).contains(probePoint) } ??
                           NSScreen.screens.first { axScreenRect(for: $0).intersects(CGRect(origin: position, size: size)) } ??
                           NSScreen.main

        guard let targetScreen, constrains(targetScreen) else {
            return
        }

        let minAllowedTopY = minAllowedTopY(for: targetScreen)

        if position.y < minAllowedTopY - 0.5 {
            isApplyingConstraint = true
            defer { isApplyingConstraint = false }

            let deltaY = minAllowedTopY - position.y
            position.y = minAllowedTopY

            if size.height > deltaY {
                size.height = max(150, size.height - deltaY)
            }

            if let newSizeValue = AXValueCreate(.cgSize, &size) {
                AXUIElementSetAttributeValue(windowElement, kAXSizeAttribute as CFString, newSizeValue)
            }
            if let newPosValue = AXValueCreate(.cgPoint, &position) {
                AXUIElementSetAttributeValue(windowElement, kAXPositionAttribute as CFString, newPosValue)
            }
        }
    }

    // MARK: - Window Snapping

    private func snapTargetFrame(for screen: NSScreen) -> NSRect {
        let extraOffset = windowMarginOffset
        let bottom = screen.visibleFrame.minY
        let top = screen.visibleFrame.maxY - extraOffset
        let height = max(100, top - bottom)
        return NSRect(
            x: screen.visibleFrame.minX,
            y: bottom,
            width: screen.visibleFrame.width,
            height: height
        )
    }

    private func cancelWindowAnimation() {
        if let timer = windowAnimationTimer {
            timer.cancel()
            windowAnimationTimer = nil
        }
        isApplyingConstraint = false
    }

    private func animateWindowFrame(
        window: AXUIElement,
        from startPos: CGPoint,
        startSize: CGSize,
        to targetPos: CGPoint,
        targetSize: CGSize,
        duration: TimeInterval = 0.18,
        updateTarget: ((_ progress: CGFloat) -> (CGPoint, CGSize))? = nil,
        completion: (() -> Void)? = nil
    ) {
        cancelWindowAnimation()
        isApplyingConstraint = true

        let startTime = CACurrentMediaTime()
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now(), repeating: .milliseconds(16))

        timer.setEventHandler { [weak self] in
            guard let self else {
                timer.cancel()
                return
            }

            let elapsed = CACurrentMediaTime() - startTime
            let rawProgress = min(1.0, elapsed / duration)
            // Cubic ease-out: 1 - (1 - t)^3
            let easedProgress = CGFloat(1.0 - pow(1.0 - rawProgress, 3))

            var currentTargetPos = targetPos
            var currentTargetSize = targetSize
            if let updateTarget {
                let updated = updateTarget(easedProgress)
                currentTargetPos = updated.0
                currentTargetSize = updated.1
            }

            let currentX = startPos.x + (currentTargetPos.x - startPos.x) * easedProgress
            let currentY = startPos.y + (currentTargetPos.y - startPos.y) * easedProgress
            let currentW = max(100, startSize.width + (currentTargetSize.width - startSize.width) * easedProgress)
            let currentH = max(100, startSize.height + (currentTargetSize.height - startSize.height) * easedProgress)

            let pos = CGPoint(x: currentX, y: currentY)
            let sz = CGSize(width: currentW, height: currentH)

            self.setAXFrame(window: window, position: pos, size: sz)

            if rawProgress >= 1.0 {
                self.windowAnimationTimer?.cancel()
                self.windowAnimationTimer = nil
                self.setAXFrame(window: window, position: currentTargetPos, size: currentTargetSize)
                self.isApplyingConstraint = false
                completion?()
            }
        }

        self.windowAnimationTimer = timer
        timer.resume()
    }

    private func applyWindowSnap(window: AXUIElement, on screen: NSScreen, preSnapSize: CGSize) {
        preSnapSizes[AXWindowKey(element: window)] = preSnapSize
        let topY = minAllowedTopY(for: screen)
        let extraOffset = windowMarginOffset
        let snapWidth = screen.visibleFrame.width
        let snapHeight = max(100, screen.visibleFrame.height - extraOffset)
        let snapX = screen.visibleFrame.minX

        let targetPos = CGPoint(x: snapX, y: topY)
        let targetSize = CGSize(width: snapWidth, height: snapHeight)

        var curPos = targetPos
        var curSize = targetSize
        var posRef: CFTypeRef?
        var sizeRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &posRef) == .success,
           let p = posRef {
            AXValueGetValue(p as! AXValue, .cgPoint, &curPos)
        }
        if AXUIElementCopyAttributeValue(window, kAXSizeAttribute as CFString, &sizeRef) == .success,
           let s = sizeRef {
            AXValueGetValue(s as! AXValue, .cgSize, &curSize)
        }

        animateWindowFrame(
            window: window,
            from: curPos,
            startSize: curSize,
            to: targetPos,
            targetSize: targetSize,
            duration: 0.18
        )
    }

    private func restoreWindowSize(window: AXUIElement, targetSize: CGSize, cursorLoc: CGPoint, initialClickOffsetY: CGFloat) {
        var curPos = CGPoint.zero
        var curSize = targetSize
        var posRef: CFTypeRef?
        var sizeRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &posRef) == .success,
           let p = posRef {
            AXValueGetValue(p as! AXValue, .cgPoint, &curPos)
        }
        if AXUIElementCopyAttributeValue(window, kAXSizeAttribute as CFString, &sizeRef) == .success,
           let s = sizeRef {
            AXValueGetValue(s as! AXValue, .cgSize, &curSize)
        }

        let clickRatio = max(0.1, min(0.9, (cursorLoc.x - curPos.x) / max(1, curSize.width)))

        func computeTarget(at loc: CGPoint) -> CGPoint {
            let targetX = loc.x - clickRatio * targetSize.width
            let targetY = loc.y - initialClickOffsetY
            return CGPoint(x: targetX, y: targetY)
        }

        let initialTargetPos = computeTarget(at: cursorLoc)

        animateWindowFrame(
            window: window,
            from: curPos,
            startSize: curSize,
            to: initialTargetPos,
            targetSize: targetSize,
            duration: 0.15,
            updateTarget: { _ in
                let currentCursor = CGEvent(source: nil)?.location ?? cursorLoc
                return (computeTarget(at: currentCursor), targetSize)
            }
        )
    }

    private func finalizeRestoredWindow(window: AXUIElement, targetSize: CGSize, cursorLoc: CGPoint, clickOffsetY: CGFloat) {
        cancelWindowAnimation()
        var curPos = CGPoint.zero
        var pRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &pRef) == .success, let p = pRef {
            AXValueGetValue(p as! AXValue, .cgPoint, &curPos)
        }

        var adjustedPos = curPos
        let inset = min(32, targetSize.width / 2)

        if cursorLoc.x < adjustedPos.x {
            adjustedPos.x = max(0, cursorLoc.x - inset)
        } else if cursorLoc.x > adjustedPos.x + targetSize.width {
            adjustedPos.x = cursorLoc.x - (targetSize.width - inset)
        }

        setAXFrame(window: window, position: adjustedPos, size: targetSize)
        constrainWindow(window)
    }

    private func setAXFrame(window: AXUIElement, position: CGPoint, size: CGSize) {
        var pos = position
        var sz = size
        if let posVal = AXValueCreate(.cgPoint, &pos) {
            AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, posVal)
        }
        if let sizeVal = AXValueCreate(.cgSize, &sz) {
            AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, sizeVal)
        }
        if let posVal = AXValueCreate(.cgPoint, &pos) {
            AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, posVal)
        }
    }

    // MARK: - Geometry Helpers

    private var resolvedIslandDisplay: (id: CGDirectDisplayID?, hasNotch: Bool) {
        if let islandDisplay { return islandDisplay }
        let screen = NSScreen.preferredNotchScreen(for: settings)
        let resolved = (id: screen?.displayID, hasNotch: !(screen?.isNotchless ?? true))
        islandDisplay = resolved
        return resolved
    }

    private var needsWindowMargin: Bool {
        let island = resolvedIslandDisplay
        return island.id != nil && !island.hasNotch
    }

    private func constrains(_ screen: NSScreen) -> Bool {
        let island = resolvedIslandDisplay
        return NotchlessWindowMargin.applies(
            toDisplay: screen.displayID,
            islandDisplayID: island.id,
            islandDisplayHasNotch: island.hasNotch
        )
    }

    private var windowMarginOffset: CGFloat {
        CGFloat(settings.notchlessWindowMarginOffset) - 4
    }

    private func minAllowedTopY(for screen: NSScreen) -> CGFloat {
        let primaryHeight = NSScreen.screens.first?.frame.height ?? screen.frame.height
        let screenAxY = primaryHeight - screen.frame.maxY
        let menuBarHeight = max(0, screen.frame.maxY - screen.visibleFrame.maxY)
        let extraOffset = windowMarginOffset
        return screenAxY + menuBarHeight + extraOffset
    }

    private func axScreenRect(for screen: NSScreen) -> CGRect {
        let primaryHeight = NSScreen.screens.first?.frame.height ?? screen.frame.height
        let sx = screen.frame.minX
        let sy = primaryHeight - screen.frame.maxY
        return CGRect(x: sx, y: sy, width: screen.frame.width, height: screen.frame.height)
    }

    private func screen(forAxPoint point: CGPoint) -> NSScreen? {
        if let match = NSScreen.screens.first(where: { axScreenRect(for: $0).contains(point) }) {
            return match
        }
        let matchingX = NSScreen.screens.filter { screen in
            let rect = axScreenRect(for: screen)
            return point.x >= rect.minX && point.x <= rect.maxX
        }
        if matchingX.count == 1 {
            return matchingX.first
        }
        if matchingX.count > 1 {
            return matchingX.min(by: { abs(axScreenRect(for: $0).midY - point.y) < abs(axScreenRect(for: $1).midY - point.y) })
        }
        return NSScreen.main
    }
}
