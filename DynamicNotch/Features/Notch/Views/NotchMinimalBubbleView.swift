//
//  NotchMinimalBubbleView.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 12/6/26.
//

import SwiftUI

struct NotchMinimalBubbleView: View {
    @ObservedObject var notchViewModel: NotchViewModel
    @ObservedObject var settingsViewModel: SettingsViewModel
    
    let content: NotchContentProtocol
    let baseSize: CGFloat
    let strokeColor: Color
    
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
    
    private let holdDuration: TimeInterval = 0.22
    private let scaleFactor: CGFloat = 1.2
    private let tapMovementTolerance: CGFloat = 8
    
    private var canExpand: Bool {
        !notchViewModel.isLocked && content.isExpandable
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
    
    private var easedSwipeProgress: CGFloat {
        let clamped = min(max(swipeProgress, 0), 1)
        return 1 - pow(1 - clamped, 2.2)
    }
    
    private var stretchedSize: CGSize {
        let progress = easedSwipeProgress
        switch swipeInteraction {
        case .dismiss:
            let compressed = max(baseSize * 0.75, baseSize - (10 * progress))
            return CGSize(width: compressed, height: compressed)
        case .restore:
            return CGSize(width: baseSize, height: baseSize + (8 * progress))
        case .horizontalDismiss:
            return CGSize(width: max(baseSize * 0.78, baseSize - (6 * progress)), height: baseSize)
        case .horizontalExpand:
            return CGSize(width: baseSize + (14 * progress), height: baseSize)
        case .simultaneousDismiss(let verticalProgress, let horizontalProgress):
            let width = max(baseSize * 0.75, baseSize - (6 * horizontalProgress))
            let height = max(baseSize * 0.75, baseSize - (8 * verticalProgress))
            return CGSize(width: width, height: height)
        case .combined(let verticalDirection, let verticalProgress, let horizontalDirection, let horizontalProgress):
            let deltaWidth = horizontalDirection == .outward ? (14 * horizontalProgress) : -(6 * horizontalProgress)
            let deltaHeight = verticalDirection == .down ? (8 * verticalProgress) : -(8 * verticalProgress)
            return CGSize(
                width: max(baseSize * 0.75, baseSize + deltaWidth),
                height: max(baseSize * 0.75, baseSize + deltaHeight)
            )
        case nil:
            return CGSize(width: baseSize, height: baseSize)
        }
    }
    
    var body: some View {
        let size = stretchedSize
        let cornerRadius = size.height * 0.5
        let hitBounds = CGRect(origin: .zero, size: size)
        
        DynamicIslandShape(cornerRadius: cornerRadius)
            .fill(.black)
            .overlay {
                DynamicIslandShape(cornerRadius: cornerRadius)
                    .stroke(strokeColor, lineWidth: 2)
            }
            .overlay {
                content.minimalView()
                    .environment(\.isNotchlessScreen, true)
                    .environment(\.notchCompactPresentationStyle, .minimal)
                    .frame(width: size.width, height: size.height)
                    .clipShape(DynamicIslandShape(cornerRadius: cornerRadius))
            }
            .frame(width: size.width, height: size.height)
            .scaleEffect(pressScale, anchor: .center)
            .shadow(color: .black.opacity(0.2), radius: 10)
            .contentShape(DynamicIslandShape(cornerRadius: cornerRadius))
            .background(
                NotchMouseSwipeMonitorRepresentable(
                    canSwipeUp: true,
                    canSwipeDown: true,
                    canSwipeHorizontal: true,
                    canTriggerDismiss: notchViewModel.canDismissWithMouseDrag,
                    canTriggerRestore: false,
                    isScrubbingContent: false,
                    onSwipeUp: dismissSecondaryActivity,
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
                    canSwipeUp: true,
                    canSwipeDown: true,
                    canSwipeHorizontal: true,
                    canTriggerDismiss: notchViewModel.canDismissWithTrackpadSwipe,
                    canTriggerRestore: false,
                    isHoveringScrollableContent: false,
                    isScrubbingContent: false,
                    onSwipeUp: dismissSecondaryActivity,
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
                        guard swipeInteraction == nil else {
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
                        let isValidPress = hitBounds.contains(value.location)
                        && isPressValidForTap
                        && !didCompleteExpandAction
                        
                        let shouldCancelScale = !isValidPress && !(shouldExpandOnHover && isHovering)
                        resetInteractionState(cancelScaleAnimation: shouldCancelScale)
                        
                        if isValidPress {
                            if shouldExpandOnClick {
                                activateAndExpand()
                            } else if let windowLink = content.windowLink {
                                windowLink()
                            } else {
                                notchViewModel.activateLiveActivity(id: content.id, expand: false)
                            }
                        }
                        
                        didCompleteExpandAction = false
                    }
            )
            .onHover { hovering in
                isHovering = hovering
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
                            guard pendingHoverExpansionToken == token, isHovering, shouldExpandOnHover else { return }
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
            .onDisappear {
                resetInteractionState(cancelScaleAnimation: true)
                didCompleteExpandAction = false
            }
    }
    
    private func activateAndExpand() {
        notchViewModel.activateLiveActivity(id: content.id, expand: true)
    }
    
    private func dismissSecondaryActivity() {
        resetSwipeStretch()
        notchViewModel.send(.dismissLiveActivity(id: content.id))
    }
    
    private func updateSwipeStretch(interaction: SwipeInteraction, progress: CGFloat) {
        withAnimation(.interactiveSpring(response: 0.22, dampingFraction: 0.85)) {
            swipeInteraction = interaction
            swipeProgress = min(max(progress, 0), 1)
        }
    }
    
    private func resetSwipeStretch() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
            swipeInteraction = nil
            swipeProgress = 0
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
            guard pressAnimationToken == token else { return }
            pressAnimationToken = nil
            withAnimation(.easeOut(duration: min(0.25, holdDuration))) {
                pressScale = 1
            }
        }
    }
    
    private func scheduleHoldExpansionIfNeeded() {
        guard pendingHoldExpansionToken == nil, shouldExpandOnHold else { return }
        
        let token = UUID()
        pendingHoldExpansionToken = token
        
        DispatchQueue.main.asyncAfter(deadline: .now() + holdDuration) {
            guard pendingHoldExpansionToken == token, isPressed, shouldExpandOnHold else { return }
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
