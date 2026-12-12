import SwiftUI
internal import AppKit

struct NotchMinimalBubbleView: View {
    @ObservedObject var notchViewModel: NotchViewModel
    @ObservedObject var settingsViewModel: SettingsViewModel

    let content: NotchContentProtocol
    let baseSize: CGFloat
    let strokeColor: Color
    var onMotionChanged: ((CGFloat, CGFloat, CGFloat) -> Void)? = nil

    @State private var isPressed = false
    @State private var pressScale: CGFloat = 1.0
    @State private var pressAnimationToken: UUID?
    @State private var pendingHoldExpansionToken: UUID?
    @State private var pendingHoverExpansionToken: UUID?
    @State private var initialPressLocation: CGPoint?
    @State private var isPressValidForTap = false
    @State private var didCompleteExpandAction = false
    @State private var isHovering = false

    @State private var swipeInteraction: SwipeInteraction?
    @State private var swipeProgress: CGFloat = 0

    @State private var lockedExpandContent: NotchContentProtocol?
    @State private var isExpanding = false

    private let holdDuration: TimeInterval = 0.22
    private let scaleFactor: CGFloat = 1.2
    private let tapMovementTolerance: CGFloat = 8
    private let maxSwipeShift: CGFloat = 14

    private var renderedContent: NotchContentProtocol {
        lockedExpandContent ?? content
    }

    private var isDuplicateOfMainNotch: Bool {
        guard let mainDisplayedID = notchViewModel.displayedContent?.id else { return false }
        return mainDisplayedID == renderedContent.id
    }

    private var canExpand: Bool {
        !isExpanding && !isDuplicateOfMainNotch && !notchViewModel.isLocked && renderedContent.isExpandable
    }

    private var expandInteraction: NotchExpandInteraction {
        notchViewModel.notchExpandInteraction
    }

    private var shouldExpandOnClick: Bool {
        canExpand && expandInteraction == .click
    }

    private var shouldExpandOnHold: Bool {
        canExpand && expandInteraction == .pressAndHold
    }

    private var shouldExpandOnHover: Bool {
        canExpand && expandInteraction == .hover
    }

    private var horizontalMotion: (extraWidth: CGFloat, shiftX: CGFloat) {
        guard !isExpanding, !isDuplicateOfMainNotch else {
            return (0, 0)
        }

        let p = max(0, min(swipeProgress, 1))
        let maxExtra = SwipeFeedbackMetrics.horizontalExpandMinimumWidth

        let extra: CGFloat
        let directionSign: CGFloat

        switch swipeInteraction {
        case .horizontalDismiss:
            extra = maxExtra * p
            directionSign = -1
        case .horizontalExpand:
            extra = maxExtra * p
            directionSign = 1
        case .simultaneousDismiss(_, let hProgress):
            let hP = max(0, min(hProgress, 1))
            extra = maxExtra * max(p, hP)
            directionSign = -1
        case .combined(_, _, let hDir, let hProgress):
            let hP = max(0, min(hProgress, 1))
            let effectiveP = max(p, hP)
            extra = maxExtra * effectiveP
            directionSign = (hDir == .outward) ? 1 : -1
        case .dismiss, .restore, nil:
            extra = 0
            directionSign = 0
        }

        let clampedExtra = max(0, min(maxExtra, extra))
        let shift = directionSign * min(maxSwipeShift, max(clampedExtra, maxSwipeShift * p))
        return (clampedExtra, shift)
    }

    var body: some View {
        Group {
            if isDuplicateOfMainNotch && !isExpanding {
                EmptyView()
            } else {
                bubbleBody
            }
        }
        .onChange(of: notchViewModel.notchModel.isPresentingExpandedLiveActivity) { _, _ in
            clearExpandLock()
        }
        .onChange(of: notchViewModel.displayedContent?.id) { _, newMainID in
            if newMainID == renderedContent.id {
                clearExpandLock()
            }
        }
        .onChange(of: content.id) { _, newContentID in
            if let locked = lockedExpandContent, locked.id != newContentID {
                clearExpandLock()
            }
        }
        .onChange(of: horizontalMotion.extraWidth) { _, newExtra in
            onMotionChanged?(newExtra, horizontalMotion.shiftX, pressScale)
        }
        .onChange(of: horizontalMotion.shiftX) { _, newShift in
            onMotionChanged?(horizontalMotion.extraWidth, newShift, pressScale)
        }
        .onChange(of: pressScale) { _, newScale in
            onMotionChanged?(horizontalMotion.extraWidth, horizontalMotion.shiftX, newScale)
        }
        .onDisappear {
            onMotionChanged?(0, 0, 1)
            clearExpandLock()
            resetSwipeStretch()
            resetInteractionState(cancelScaleAnimation: true)
            didCompleteExpandAction = false
        }
    }

    private var bubbleBody: some View {
        let motion = horizontalMotion
        let width = baseSize + motion.extraWidth
        let height = baseSize
        let contentStretchX = width / max(1, baseSize)
        let cornerRadius = min(width, height) * 0.5
        let hitBounds = CGRect(origin: .zero, size: CGSize(width: width, height: height))

        return ZStack {
            DynamicIslandShape(cornerRadius: cornerRadius)
                .fill(.black)

            DynamicIslandShape(cornerRadius: cornerRadius)
                .stroke(strokeColor, lineWidth: 2)

            renderedContent.minimalView()
                .environment(\.isNotchlessScreen, true)
                .environment(\.notchCompactPresentationStyle, .minimal)
                .scaleEffect(x: contentStretchX, y: 1, anchor: .center)
                .frame(width: width, height: height)
                .clipShape(DynamicIslandShape(cornerRadius: cornerRadius))
        }
        .frame(width: width, height: height)
        .offset(x: motion.shiftX)
        .scaleEffect(pressScale, anchor: .center)
        .shadow(color: .black.opacity(0.2), radius: 10)
        .contentShape(DynamicIslandShape(cornerRadius: cornerRadius))
        .background(
            NotchMouseSwipeMonitorRepresentable(
                canSwipeUp: false,
                canSwipeDown: false,
                canSwipeHorizontal: !isExpanding && !isDuplicateOfMainNotch,
                canTriggerDismiss: !isExpanding && !isDuplicateOfMainNotch && notchViewModel.canDismissWithMouseDrag,
                canTriggerRestore: false,
                isScrubbingContent: false,
                isRightAnchored: true,
                onSwipeUp: {},
                onSwipeDown: {},
                onSwipeHorizontalDismiss: dismissSecondaryActivity,
                onSwipeHorizontalRestore: {},
                onSwipeStretchChanged: { interaction, progress in
                    updateSwipeStretch(interaction: interaction, progress: progress)
                },
                onSwipeStretchReset: resetSwipeStretch
            )
        )
        .background(
            NotchSwipeDismissMonitorRepresentable(
                canSwipeUp: false,
                canSwipeDown: false,
                canSwipeHorizontal: !isExpanding && !isDuplicateOfMainNotch,
                canTriggerDismiss: !isExpanding && !isDuplicateOfMainNotch && notchViewModel.canDismissWithTrackpadSwipe,
                canTriggerRestore: false,
                isHoveringScrollableContent: false,
                isScrubbingContent: false,
                isRightAnchored: true,
                onSwipeUp: {},
                onSwipeDown: {},
                onSwipeHorizontalDismiss: dismissSecondaryActivity,
                onSwipeHorizontalRestore: {},
                onSwipeStretchChanged: { interaction, progress in
                    updateSwipeStretch(interaction: interaction, progress: progress)
                },
                onSwipeStretchReset: resetSwipeStretch
            )
        )
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    guard !isExpanding, !isDuplicateOfMainNotch, swipeInteraction == nil else {
                        resetInteractionState(cancelScaleAnimation: true)
                        return
                    }

                    guard hitBounds.contains(value.location) else {
                        isPressValidForTap = false
                        resetInteractionState(cancelScaleAnimation: true)
                        return
                    }

                    if !isPressed {
                        isPressed = true
                        initialPressLocation = value.location
                        isPressValidForTap = true
                        didCompleteExpandAction = false

                        if !shouldExpandOnHover {
                            startPressAnimation()
                        }
                    }

                    if let initialPressLocation {
                        let dx = value.location.x - initialPressLocation.x
                        let dy = value.location.y - initialPressLocation.y
                        if hypot(dx, dy) > tapMovementTolerance {
                            isPressValidForTap = false
                            pendingHoldExpansionToken = nil
                        }
                    }

                    if isPressValidForTap {
                        scheduleHoldExpansionIfNeeded()
                    }
                }
                .onEnded { value in
                    guard !isExpanding, !isDuplicateOfMainNotch else { return }

                    let isValidPress = hitBounds.contains(value.location)
                    && isPressValidForTap
                    && !didCompleteExpandAction

                    let shouldCancelScale = !isValidPress && !(shouldExpandOnHover && isHovering)
                    resetInteractionState(cancelScaleAnimation: shouldCancelScale)

                    if isValidPress {
                        if shouldExpandOnClick {
                            activateAndExpand()
                        } else if let windowLink = renderedContent.windowLink {
                            windowLink()
                        } else {
                            notchViewModel.activateLiveActivity(id: renderedContent.id, expand: false)
                        }
                    }

                    didCompleteExpandAction = false
                }
        )
        .onHover { hovering in
            isHovering = hovering
            guard !isExpanding, !isDuplicateOfMainNotch else { return }

            if hovering {
                if notchViewModel.isNotchHoverHapticEnabled {
                    NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
                }
                if shouldExpandOnHover {
                    pressAnimationToken = nil
                    withAnimation(.easeOut(duration: min(0.25, holdDuration))) {
                        pressScale = scaleFactor
                    }
                    let token = UUID()
                    pendingHoverExpansionToken = token
                    DispatchQueue.main.asyncAfter(deadline: .now() + holdDuration) {
                        guard pendingHoverExpansionToken == token, isHovering, shouldExpandOnHover, !isExpanding, !isDuplicateOfMainNotch else { return }
                        pendingHoverExpansionToken = nil
                        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                        resetInteractionState(cancelScaleAnimation: true)
                        activateAndExpand()
                    }
                }
            } else {
                pendingHoverExpansionToken = nil
                if shouldExpandOnHover {
                    resetInteractionState(cancelScaleAnimation: true)
                }
            }
        }
        .contextMenu {
            NotchContextMenu(settingsViewModel: settingsViewModel)
        }
    }

    private func clearExpandLock() {
        isExpanding = false
        lockedExpandContent = nil
    }

    private func activateAndExpand() {
        let targetID = renderedContent.id
        lockedExpandContent = renderedContent
        isExpanding = true
        pendingHoldExpansionToken = nil
        pendingHoverExpansionToken = nil
        resetSwipeStretch()
        resetInteractionState(cancelScaleAnimation: true)
        notchViewModel.activateLiveActivity(id: targetID, expand: true)
    }

    private func dismissSecondaryActivity() {
        guard !isExpanding else { return }
        let targetID = renderedContent.id
        clearExpandLock()
        resetSwipeStretch()
        resetInteractionState(cancelScaleAnimation: true)
        notchViewModel.send(.dismissLiveActivity(id: targetID))
    }

    private func updateSwipeStretch(interaction: SwipeInteraction, progress: CGFloat) {
        let boundedProgress = max(0, min(progress, 1))
        DispatchQueue.main.async {
            guard !isExpanding, !isDuplicateOfMainNotch else { return }
            withAnimation(.interactiveSpring(response: 0.14, dampingFraction: 0.88)) {
                swipeInteraction = interaction
                swipeProgress = boundedProgress
            }
        }
    }

    private func resetSwipeStretch() {
        DispatchQueue.main.async {
            guard swipeInteraction != nil || swipeProgress != 0 else { return }
            withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
                swipeInteraction = nil
                swipeProgress = 0
            }
        }
    }

    private func startPressAnimation() {
        let token = UUID()
        pressAnimationToken = token
        pressScale = 1

        withAnimation(.easeInOut(duration: holdDuration)) {
            pressScale = scaleFactor
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + holdDuration) {
            guard pressAnimationToken == token, !isExpanding else { return }
            pressAnimationToken = nil
            withAnimation(.easeOut(duration: min(0.25, holdDuration))) {
                pressScale = 1
            }
        }
    }

    private func scheduleHoldExpansionIfNeeded() {
        guard pendingHoldExpansionToken == nil, shouldExpandOnHold, !isExpanding, !isDuplicateOfMainNotch else { return }

        let token = UUID()
        pendingHoldExpansionToken = token

        DispatchQueue.main.asyncAfter(deadline: .now() + holdDuration) {
            guard pendingHoldExpansionToken == token, isPressed, shouldExpandOnHold, !isExpanding, !isDuplicateOfMainNotch else { return }
            pendingHoldExpansionToken = nil
            didCompleteExpandAction = true
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            resetInteractionState(cancelScaleAnimation: true)
            activateAndExpand()
        }
    }

    private func resetInteractionState(cancelScaleAnimation: Bool) {
        isPressed = false
        initialPressLocation = nil
        isPressValidForTap = false
        pendingHoldExpansionToken = nil
        if cancelScaleAnimation {
            pressAnimationToken = nil
            withAnimation(.easeOut(duration: 0.16)) {
                pressScale = 1
            }
        }
    }
}
