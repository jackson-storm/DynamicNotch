//
//  GestureCoordinator.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 11/3/26.
//

import SwiftUI
import Combine

@MainActor
final class GestureCoordinator: ObservableObject {
    @Published private(set) var swipeStretchProgress: CGFloat = 0
    @Published private(set) var verticalSwipeStretchProgress: CGFloat = 0
    @Published private(set) var horizontalSwipeStretchProgress: CGFloat = 0
    @Published private(set) var swipeInteraction: SwipeInteraction?

    private var swipeStretchResetWorkItem: DispatchWorkItem?

    var isSwipeInteractionActive: Bool {
        swipeInteraction != nil
    }

    var easedSwipeStretchProgress: CGFloat {
        easedProgress(for: swipeStretchProgress)
    }

    func easedProgress(for rawProgress: CGFloat) -> CGFloat {
        let progress = max(0, Double(rawProgress))
        return CGFloat(1.0 - exp(-2.2 * progress))
    }

    // MARK: - Gesture Capability Checks

    struct Context {
        let settings: NotchSettingsProviding
        let isLocked: Bool
        let isActivityPresentationHidden: Bool
        let hasTemporaryNotification: Bool
        let hasRealDisplayedContent: Bool
        let isExpandedPresentation: Bool
        let canRestoreDismissedContent: Bool
    }

    func canDismissWithMouseDrag(context: Context) -> Bool {
        canDismissWithMouseDrag(
            isLocked: context.isLocked,
            isActivityPresentationHidden: context.isActivityPresentationHidden,
            hasTemporaryNotification: context.hasTemporaryNotification,
            hasRealDisplayedContent: context.hasRealDisplayedContent
        )
    }

    func canRestoreWithMouseDrag(context: Context) -> Bool {
        canRestoreWithMouseDrag(
            isLocked: context.isLocked,
            isLiveActivityExpanded: context.isExpandedPresentation,
            canRestoreDismissedContent: context.canRestoreDismissedContent,
            hasRealDisplayedContent: context.hasRealDisplayedContent
        )
    }

    func canDismissWithTrackpadSwipe(context: Context) -> Bool {
        canDismissWithTrackpadSwipe(
            isLocked: context.isLocked,
            isActivityPresentationHidden: context.isActivityPresentationHidden,
            hasTemporaryNotification: context.hasTemporaryNotification,
            hasRealDisplayedContent: context.hasRealDisplayedContent
        )
    }

    func canRestoreWithTrackpadSwipe(context: Context) -> Bool {
        canRestoreWithTrackpadSwipe(
            isLocked: context.isLocked,
            isLiveActivityExpanded: context.isExpandedPresentation,
            canRestoreDismissedContent: context.canRestoreDismissedContent,
            hasRealDisplayedContent: context.hasRealDisplayedContent
        )
    }

    func canDismissWithMouseDrag(
        isLocked: Bool,
        isActivityPresentationHidden: Bool,
        hasTemporaryNotification: Bool,
        hasRealDisplayedContent: Bool
    ) -> Bool {
        (!isActivityPresentationHidden || isLocked || hasTemporaryNotification) &&
        hasRealDisplayedContent
    }

    func canRestoreWithMouseDrag(
        isLocked: Bool,
        isLiveActivityExpanded: Bool,
        canRestoreDismissedContent: Bool,
        hasRealDisplayedContent: Bool = false
    ) -> Bool {
        guard !isLocked else { return false }
        guard !isLiveActivityExpanded else { return false }
        return canRestoreDismissedContent
    }

    func canDismissWithTrackpadSwipe(
        isLocked: Bool,
        isActivityPresentationHidden: Bool,
        hasTemporaryNotification: Bool,
        hasRealDisplayedContent: Bool
    ) -> Bool {
        (!isActivityPresentationHidden || isLocked || hasTemporaryNotification) &&
        hasRealDisplayedContent
    }

    func canRestoreWithTrackpadSwipe(
        isLocked: Bool,
        isLiveActivityExpanded: Bool,
        canRestoreDismissedContent: Bool,
        hasRealDisplayedContent: Bool = false
    ) -> Bool {
        guard !isLocked else { return false }
        guard !isLiveActivityExpanded else { return false }
        return canRestoreDismissedContent
    }

    func canDismissWithHorizontalTrackpadSwipe(
        canDismissWithTrackpadSwipe: Bool,
        isDisplayingExpandedLiveActivity: Bool,
        notchHeight: CGFloat,
        baseHeight: CGFloat
    ) -> Bool {
        canDismissWithTrackpadSwipe
    }

    func canDismissWithHorizontalMouseDrag(
        canDismissWithMouseDrag: Bool
    ) -> Bool {
        canDismissWithMouseDrag
    }

    func canStretchWithMouseDrag(
        isMouseDragEnabled: Bool,
        isSwipeGesturesEnabled: Bool,
        isLocked: Bool
    ) -> Bool {
        guard !isLocked else { return false }
        return isMouseDragEnabled && isSwipeGesturesEnabled
    }

    func canStretchWithTrackpadSwipe(
        isTrackpadSwipeEnabled: Bool,
        isSwipeGesturesEnabled: Bool,
        isLocked: Bool
    ) -> Bool {
        guard !isLocked else { return false }
        return isTrackpadSwipeEnabled && isSwipeGesturesEnabled
    }

    // MARK: - Swipe Stretch State Updates

    func updateSwipeStretch(for interaction: SwipeInteraction, progress: CGFloat) {
        swipeStretchResetWorkItem?.cancel()
        swipeStretchResetWorkItem = nil

        let clampedProgress = max(progress, 0)
        guard swipeInteraction != interaction || abs(swipeStretchProgress - clampedProgress) > 0.001 else {
            return
        }

        let shouldAnimateSwitch = didSwipeDirectionChange(from: swipeInteraction, to: interaction)

        let applyUpdate = {
            self.swipeInteraction = interaction
            self.swipeStretchProgress = clampedProgress

            switch interaction {
            case .simultaneousDismiss(let vertical, let horizontal):
                self.verticalSwipeStretchProgress = max(0, vertical)
                self.horizontalSwipeStretchProgress = max(0, horizontal)
            case .combined(_, let vertical, _, let horizontal):
                self.verticalSwipeStretchProgress = max(0, vertical)
                self.horizontalSwipeStretchProgress = max(0, horizontal)
            case .dismiss:
                self.verticalSwipeStretchProgress = clampedProgress
                self.horizontalSwipeStretchProgress = 0
            case .horizontalDismiss, .horizontalExpand:
                self.verticalSwipeStretchProgress = 0
                self.horizontalSwipeStretchProgress = clampedProgress
            case .restore:
                self.verticalSwipeStretchProgress = clampedProgress
                self.horizontalSwipeStretchProgress = 0
            }
        }

        if shouldAnimateSwitch {
            withAnimation(.spring(response: 0.15)) {
                applyUpdate()
            }
        } else {
            applyUpdate()
        }
    }

    private func didSwipeDirectionChange(from old: SwipeInteraction?, to new: SwipeInteraction) -> Bool {
        guard let old else { return false }

        switch (old, new) {
        case (.dismiss, .dismiss),
             (.restore, .restore),
             (.horizontalDismiss, .horizontalDismiss),
             (.horizontalExpand, .horizontalExpand),
             (.simultaneousDismiss, .simultaneousDismiss):
            return false
        case (.combined(let oldVDir, _, let oldHDir, _), .combined(let newVDir, _, let newHDir, _)):
            return oldVDir != newVDir || oldHDir != newHDir
        default:
            return true
        }
    }

    func resetSwipeStretch(animation: Animation?) {
        guard swipeStretchProgress > 0 || verticalSwipeStretchProgress > 0 || horizontalSwipeStretchProgress > 0 || swipeInteraction != nil else {
            return
        }

        swipeStretchResetWorkItem?.cancel()

        let workItem = DispatchWorkItem { [weak self] in
            self?.applySwipeStretchReset(animation: animation)
        }
        swipeStretchResetWorkItem = workItem
        DispatchQueue.main.async(execute: workItem)
    }

    func applySwipeStretchReset(animation: Animation?) {
        swipeStretchResetWorkItem?.cancel()
        swipeStretchResetWorkItem = nil
        guard swipeStretchProgress > 0 || verticalSwipeStretchProgress > 0 || horizontalSwipeStretchProgress > 0 || swipeInteraction != nil else {
            return
        }

        withAnimation(animation) {
            swipeStretchProgress = 0
            verticalSwipeStretchProgress = 0
            horizontalSwipeStretchProgress = 0
            swipeInteraction = nil
        }
    }

    // MARK: - Interactive Geometry & Feedback Calculation

    func interactiveNotchSize(
        model: NotchModel,
        focusCloseStretchWidth: CGFloat = 0,
        focusCloseStretchHeight: CGFloat = 0,
        notchPulseWidth: CGFloat = 0,
        notchPulseHeight: CGFloat = 0
    ) -> CGSize {
        let baseSize = model.size
        let progress = easedSwipeStretchProgress
        let calculatedSize: CGSize

        switch swipeInteraction {
        case .dismiss:
            if model.isPresentingExpandedLiveActivity || baseSize.height > model.baseHeight + 1 {
                let heightCompression = min(
                    max(baseSize.height * SwipeFeedbackMetrics.expandedDismissHeightFactor, SwipeFeedbackMetrics.expandedDismissMinimumHeight),
                    SwipeFeedbackMetrics.expandedDismissMaximumHeight
                )

                let minHeight = model.isDynamicIsland ? model.baseHeight * 0.75 : model.baseHeight - 4
                calculatedSize = CGSize(
                    width: baseSize.width,
                    height: max(minHeight, baseSize.height - (heightCompression * progress))
                )
            } else {
                let widthCompression = min(
                    max(baseSize.width * SwipeFeedbackMetrics.collapsedDismissWidthFactor, SwipeFeedbackMetrics.collapsedDismissMinimumWidth),
                    SwipeFeedbackMetrics.collapsedDismissMaximumWidth
                )

                let targetWidth = deceleratedWidthTowardsBase(
                    currentWidth: baseSize.width,
                    baseWidth: model.baseWidth,
                    nominalCompression: widthCompression,
                    progress: progress,
                    isDynamicIsland: model.isDynamicIsland
                )

                calculatedSize = CGSize(
                    width: targetWidth,
                    height: baseSize.height
                )
            }

        case .horizontalDismiss:
            let widthCompression = min(
                max(baseSize.width * SwipeFeedbackMetrics.collapsedDismissWidthFactor, SwipeFeedbackMetrics.collapsedDismissMinimumWidth),
                SwipeFeedbackMetrics.collapsedDismissMaximumWidth
            )

            let targetWidth = deceleratedWidthTowardsBase(
                currentWidth: baseSize.width,
                baseWidth: model.baseWidth,
                nominalCompression: widthCompression,
                progress: progress,
                isDynamicIsland: model.isDynamicIsland
            )

            calculatedSize = CGSize(
                width: targetWidth,
                height: baseSize.height
            )

        case .horizontalExpand:
            let nominalWidthExpansion = max(
                baseSize.width * SwipeFeedbackMetrics.horizontalExpandWidthFactor,
                SwipeFeedbackMetrics.horizontalExpandMinimumWidth
            )
            let widthExpansion = deceleratedExpansion(
                nominalExpansion: nominalWidthExpansion,
                progress: progress
            )

            calculatedSize = CGSize(
                width: baseSize.width + widthExpansion,
                height: baseSize.height
            )

        case .simultaneousDismiss:
            let easedHProgress = easedProgress(for: horizontalSwipeStretchProgress)
            let easedVProgress = easedProgress(for: verticalSwipeStretchProgress)

            let widthCompression = min(
                max(baseSize.width * SwipeFeedbackMetrics.collapsedDismissWidthFactor, SwipeFeedbackMetrics.collapsedDismissMinimumWidth),
                SwipeFeedbackMetrics.collapsedDismissMaximumWidth
            )

            if model.isPresentingExpandedLiveActivity || baseSize.height > model.baseHeight + 1 {
                let targetWidth = deceleratedWidthTowardsBase(
                    currentWidth: baseSize.width,
                    baseWidth: model.baseWidth,
                    nominalCompression: widthCompression,
                    progress: easedHProgress,
                    isDynamicIsland: model.isDynamicIsland
                )

                let heightCompression = min(
                    max(baseSize.height * SwipeFeedbackMetrics.expandedDismissHeightFactor, SwipeFeedbackMetrics.expandedDismissMinimumHeight),
                    SwipeFeedbackMetrics.expandedDismissMaximumHeight
                )

                let minHeight = model.isDynamicIsland ? model.baseHeight * 0.75 : model.baseHeight - 4
                let targetHeight = max(minHeight, baseSize.height - (heightCompression * easedVProgress))

                calculatedSize = CGSize(
                    width: targetWidth,
                    height: targetHeight
                )
            } else {
                let combinedProgress = max(easedHProgress, easedVProgress)
                let targetWidth = deceleratedWidthTowardsBase(
                    currentWidth: baseSize.width,
                    baseWidth: model.baseWidth,
                    nominalCompression: widthCompression,
                    progress: combinedProgress,
                    isDynamicIsland: model.isDynamicIsland
                )

                calculatedSize = CGSize(
                    width: targetWidth,
                    height: baseSize.height
                )
            }

        case .restore:
            if model.isPresentingExpandedLiveActivity || baseSize.height > model.baseHeight + 1 {
                let nominalHeightExpansion = min(
                    max(
                        baseSize.height * SwipeFeedbackMetrics.verticalExpandHeightFactor,
                        SwipeFeedbackMetrics.verticalExpandMinimumHeight
                    ),
                    SwipeFeedbackMetrics.verticalExpandMaximumHeight
                )
                let heightExpansion = deceleratedExpansion(
                    nominalExpansion: nominalHeightExpansion,
                    progress: progress
                )
                calculatedSize = CGSize(
                    width: baseSize.width,
                    height: baseSize.height + heightExpansion
                )
            } else {
                let nominalWidthExpansion = max(
                    baseSize.width * SwipeFeedbackMetrics.horizontalExpandWidthFactor,
                    SwipeFeedbackMetrics.horizontalExpandMinimumWidth
                )
                let widthExpansion = deceleratedExpansion(
                    nominalExpansion: nominalWidthExpansion,
                    progress: progress
                )

                calculatedSize = CGSize(
                    width: baseSize.width + widthExpansion,
                    height: baseSize.height
                )
            }

        case .combined(let vDir, _, let hDir, _):
            let easedHProgress = easedProgress(for: horizontalSwipeStretchProgress)
            let easedVProgress = easedProgress(for: verticalSwipeStretchProgress)

            if model.isPresentingExpandedLiveActivity || baseSize.height > model.baseHeight + 1 {
                let targetWidth: CGFloat
                if hDir == .inward {
                    let widthCompression = min(
                        max(baseSize.width * SwipeFeedbackMetrics.collapsedDismissWidthFactor, SwipeFeedbackMetrics.collapsedDismissMinimumWidth),
                        SwipeFeedbackMetrics.collapsedDismissMaximumWidth
                    )
                    targetWidth = deceleratedWidthTowardsBase(
                        currentWidth: baseSize.width,
                        baseWidth: model.baseWidth,
                        nominalCompression: widthCompression,
                        progress: easedHProgress,
                        isDynamicIsland: model.isDynamicIsland
                    )
                } else {
                    let nominalWidthExpansion = min(
                        max(
                            baseSize.width * SwipeFeedbackMetrics.expandedHorizontalExpandWidthFactor,
                            SwipeFeedbackMetrics.expandedHorizontalExpandMinimumWidth
                        ),
                        SwipeFeedbackMetrics.expandedHorizontalExpandMaximumWidth
                    )
                    targetWidth = baseSize.width + deceleratedExpansion(
                        nominalExpansion: nominalWidthExpansion,
                        progress: easedHProgress
                    )
                }

                let targetHeight: CGFloat
                if vDir == .up {
                    let heightCompression = min(
                        max(baseSize.height * SwipeFeedbackMetrics.expandedDismissHeightFactor, SwipeFeedbackMetrics.expandedDismissMinimumHeight),
                        SwipeFeedbackMetrics.expandedDismissMaximumHeight
                    )
                    let minHeight = model.isDynamicIsland ? model.baseHeight * 0.75 : model.baseHeight - 4
                    targetHeight = max(minHeight, baseSize.height - (heightCompression * easedVProgress))
                } else {
                    let nominalHeightExpansion = min(
                        max(
                            baseSize.height * SwipeFeedbackMetrics.verticalExpandHeightFactor,
                            SwipeFeedbackMetrics.verticalExpandMinimumHeight
                        ),
                        SwipeFeedbackMetrics.verticalExpandMaximumHeight
                    )
                    targetHeight = baseSize.height + deceleratedExpansion(
                        nominalExpansion: nominalHeightExpansion,
                        progress: easedVProgress
                    )
                }

                calculatedSize = CGSize(
                    width: targetWidth,
                    height: targetHeight
                )
            } else {
                let isCompressing: Bool
                let effectiveProgress: CGFloat

                let vIsCompress = (vDir == .up)
                let hIsCompress = (hDir == .inward)

                if vIsCompress == hIsCompress {
                    isCompressing = vIsCompress
                    effectiveProgress = max(easedHProgress, easedVProgress)
                } else {
                    if easedHProgress >= easedVProgress {
                        isCompressing = hIsCompress
                        effectiveProgress = easedHProgress
                    } else {
                        isCompressing = vIsCompress
                        effectiveProgress = easedVProgress
                    }
                }

                let targetWidth: CGFloat
                if isCompressing {
                    let widthCompression = min(
                        max(baseSize.width * SwipeFeedbackMetrics.collapsedDismissWidthFactor, SwipeFeedbackMetrics.collapsedDismissMinimumWidth),
                        SwipeFeedbackMetrics.collapsedDismissMaximumWidth
                    )
                    targetWidth = deceleratedWidthTowardsBase(
                        currentWidth: baseSize.width,
                        baseWidth: model.baseWidth,
                        nominalCompression: widthCompression,
                        progress: effectiveProgress,
                        isDynamicIsland: model.isDynamicIsland
                    )
                } else {
                    let nominalWidthExpansion = max(
                        baseSize.width * SwipeFeedbackMetrics.horizontalExpandWidthFactor,
                        SwipeFeedbackMetrics.horizontalExpandMinimumWidth
                    )
                    targetWidth = baseSize.width + deceleratedExpansion(
                        nominalExpansion: nominalWidthExpansion,
                        progress: effectiveProgress
                    )
                }

                calculatedSize = CGSize(
                    width: targetWidth,
                    height: baseSize.height
                )
            }

        case nil:
            calculatedSize = baseSize
        }

        return CGSize(
            width: max(model.baseWidth, calculatedSize.width + focusCloseStretchWidth + notchPulseWidth),
            height: calculatedSize.height + focusCloseStretchHeight + notchPulseHeight
        )
    }

    func dynamicIslandCornerRadiusExpansion(
        isDynamicIsland: Bool,
        modelHeight: CGFloat = 0,
        baseHeight: CGFloat = 0
    ) -> CGFloat {
        if isDynamicIsland && swipeInteraction != nil {
            return SwipeFeedbackMetrics.swipeCornerRadiusExpansion * easedSwipeStretchProgress
        }
        return 0
    }

    func contentResizeBlurRadius() -> CGFloat {
        let dismissProgress = activeDismissProgress(for: swipeInteraction)
        if dismissProgress > 0 {
            return SwipeFeedbackMetrics.dismissBlurRadius * dismissProgress
        }

        let progress = min(1.0, easedSwipeStretchProgress)
        switch swipeInteraction {
        case .restore, .horizontalExpand, .combined:
            return SwipeFeedbackMetrics.restoreBlurRadius * progress
        case .dismiss, .horizontalDismiss, .simultaneousDismiss, nil:
            return 0
        }
    }

    func contentResizeOpacity() -> Double {
        let opacityReduction = combinedDismissOpacityProgress(for: swipeInteraction) * SwipeFeedbackMetrics.dismissOpacityReduction
        if opacityReduction > 0 {
            return max(0, 1 - opacityReduction)
        }

        let progress = Double(easedSwipeStretchProgress)
        switch swipeInteraction {
        case .restore, .horizontalExpand, .combined:
            return max(0, 1 - (SwipeFeedbackMetrics.restoreOpacityReduction * progress))
        case .dismiss, .horizontalDismiss, .simultaneousDismiss, nil:
            return 1
        }
    }

    private func combinedDismissOpacityProgress(for interaction: SwipeInteraction?) -> Double {
        switch interaction {
        case .dismiss, .horizontalDismiss:
            return Double(min(1.0, easedSwipeStretchProgress))
        case .simultaneousDismiss:
            let v = Double(min(1.0, easedProgress(for: verticalSwipeStretchProgress)))
            let h = Double(min(1.0, easedProgress(for: horizontalSwipeStretchProgress)))
            return v + h
        case .combined(let vDir, _, let hDir, _):
            let v = (vDir == .up) ? Double(min(1.0, easedProgress(for: verticalSwipeStretchProgress))) : 0
            let h = (hDir == .inward) ? Double(min(1.0, easedProgress(for: horizontalSwipeStretchProgress))) : 0
            return v + h
        case .restore, .horizontalExpand, nil:
            return 0
        }
    }

    private func activeDismissProgress(for interaction: SwipeInteraction?) -> CGFloat {
        switch interaction {
        case .dismiss, .horizontalDismiss:
            return min(1.0, easedSwipeStretchProgress)
        case .simultaneousDismiss:
            return min(1.0, easedProgress(for: max(verticalSwipeStretchProgress, horizontalSwipeStretchProgress)))
        case .combined(let vDir, _, let hDir, _):
            let vDismiss = (vDir == .up) ? verticalSwipeStretchProgress : 0
            let hDismiss = (hDir == .inward) ? horizontalSwipeStretchProgress : 0
            let rawDismiss = max(vDismiss, hDismiss)
            return rawDismiss > 0 ? min(1.0, easedProgress(for: rawDismiss)) : 0
        case .restore, .horizontalExpand, nil:
            return 0
        }
    }

    func deceleratedExpansion(
        nominalExpansion: CGFloat,
        progress: CGFloat
    ) -> CGFloat {
        guard progress > 0, nominalExpansion > 0 else { return 0 }
        let p = Double(progress)
        let curve = CGFloat(tanh(p) + 0.35 * log(1.0 + p))
        return nominalExpansion * curve
    }

    private func deceleratedWidthTowardsBase(
        currentWidth: CGFloat,
        baseWidth: CGFloat,
        nominalCompression: CGFloat,
        progress: CGFloat,
        isDynamicIsland: Bool = false
    ) -> CGFloat {
        let distanceToBase = currentWidth - baseWidth
        guard distanceToBase > 0, progress > 0 else {
            return max(baseWidth, currentWidth)
        }

        let effectiveCompression = min(nominalCompression, distanceToBase)
        let actualCompression = effectiveCompression * progress
        return max(baseWidth, currentWidth - actualCompression)
    }
}
