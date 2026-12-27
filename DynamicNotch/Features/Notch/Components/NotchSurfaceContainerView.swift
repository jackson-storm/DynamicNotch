import SwiftUI

struct NotchSurfaceContainerView: View {
    @ObservedObject var notchViewModel: NotchViewModel
    @ObservedObject var settingsViewModel: SettingsViewModel
    
    var suppressesStroke: Bool = false
    
    var body: some View {
        notchSurface
            .background {
                backdropBlurLayer
            }
            .overlay {
                contentOverlayWrapped
            }
            .overlay(alignment: .top) {
                if notchViewModel.isDynamicIsland,
                   notchViewModel.notchModel.baseWidth > 0,
                   notchViewModel.notchModel.baseHeight > 0 {
                    DynamicIslandShape(cornerRadius: notchViewModel.notchModel.baseHeight * 0.5)
                        .fill(.black)
                        .frame(width: notchViewModel.notchModel.baseWidth - 2, height: notchViewModel.notchModel.baseHeight - 2)
                        .offset(x: -notchViewModel.splitLeadingOffsetX, y: 1)
                        .allowsHitTesting(false)
                }
            }
    }
    
    @ViewBuilder
    private var notchSurface: some View {
        let isDynamicIsland = notchViewModel.isDynamicIsland
        NotchBackgroundSurface(
            topCornerRadius: notchViewModel.interactiveCornerRadius.top,
            bottomCornerRadius: notchViewModel.interactiveCornerRadius.bottom,
            isDynamicIsland: isDynamicIsland,
            dynamicIslandCornerRadius: notchViewModel.dynamicIslandCornerRadius,
            strokeColor: shouldShowStroke ? visibleStrokeColor : .clear,
            height: notchViewModel.interactiveNotchSize.height,
            baseWidth: notchViewModel.notchModel.baseWidth,
            baseHeight: notchViewModel.notchModel.baseHeight
        )
        .shadow(
            color: (notchViewModel.presentedNotchSize.height >= notchViewModel.notchModel.baseHeight + 30)
            ? .black.opacity(0.3) : .clear, radius: 30
        )
        .scaleEffect(
            x: shouldApplyPressScale ? notchViewModel.pressScale : 1,
            y: shouldApplyPressScale ? notchViewModel.pressScale : 1,
            anchor: isDynamicIsland ? .center : .top
        )
        .scaleEffect(
            notchViewModel.collapseScale,
            anchor: notchViewModel.isDynamicIsland ? .center : .top
        )
    }
    
    @ViewBuilder
    private var contentOverlayWrapped: some View {
        let isDynamicIsland = notchViewModel.isDynamicIsland
        let presentedSize = notchViewModel.presentedNotchSize
        if notchViewModel.isDynamicIsland {
            contentOverlay
                .environment(\.isNotchlessScreen, true)
                .frame(width: presentedSize.width, height: presentedSize.height)
                .mask {
                    DynamicIslandShape(
                        cornerRadius: max(0, notchViewModel.dynamicIslandCornerRadius - 2)
                    )
                    .padding(.horizontal, 2)
                    .padding(.vertical, 2)
                        .scaleEffect(
                            x: shouldApplyPressScale ? notchViewModel.pressScale : 1,
                            y: shouldApplyPressScale ? notchViewModel.pressScale : 1,
                            anchor: isDynamicIsland ? .center : .top
                        )
                        .scaleEffect(
                            notchViewModel.collapseScale,
                            anchor: notchViewModel.isDynamicIsland ? .center : .top
                        )
                }
        } else {
            contentOverlay
                .environment(\.isNotchlessScreen, false)
                .frame(width: presentedSize.width, height: presentedSize.height)
                .mask {
                    NotchShape(
                        topCornerRadius: max(0, notchViewModel.interactiveCornerRadius.top - 2),
                        bottomCornerRadius: max(0, notchViewModel.interactiveCornerRadius.bottom - 2)
                    )
                    .padding(.horizontal, 5)
                    .padding(.bottom, 3)
                    .scaleEffect(
                        x: shouldApplyPressScale ? notchViewModel.pressScale : 1,
                        y: shouldApplyPressScale ? notchViewModel.pressScale : 1,
                        anchor: isDynamicIsland ? .center : .top
                    )
                    .scaleEffect(
                        notchViewModel.collapseScale,
                        anchor: notchViewModel.isDynamicIsland ? .center : .top
                    )
                }
        }
    }
    
    @ViewBuilder
    private var contentOverlay: some View {
        if let content = notchViewModel.displayedContent {
            renderedContentView(for: content)
                .scaleEffect(
                    x: shouldApplyPressScale ? notchViewModel.pressScale : 1,
                    y: shouldApplyPressScale ? notchViewModel.pressScale : 1,
                    anchor: notchViewModel.isDynamicIsland ? .center : .top
                )
                .scaleEffect(
                    notchViewModel.collapseScale,
                    anchor: notchViewModel.isDynamicIsland ? .center : .top
                )

                .resizeAwareBlur(
                    size: notchViewModel.interactiveNotchSize,
                    baseSize: notchViewModel.displayedBaseNotchSize,
                    baseHeight: notchViewModel.notchModel.baseHeight,
                    anchor: .center,
                    isResizeEffectEnabled: content.usesContentResizeEffect,
                    interactiveBlur: notchViewModel.contentResizeBlurRadius,
                    interactiveOpacity: notchViewModel.contentResizeOpacity,
                    swipeProgress: notchViewModel.easedSwipeStretchProgress,
                    swipeInteraction: notchViewModel.swipeInteraction
                )
                .id(notchViewModel.displayedPresentationID)
                .transition(
                    notchViewModel.contentTransition(
                        notchWidth: notchViewModel.presentedNotchSize.width,
                        notchHeight: notchViewModel.presentedNotchSize.height,
                        baseWidth: notchViewModel.notchModel.baseWidth,
                        baseHeight: notchViewModel.notchModel.baseHeight,
                        isExpandedPresentation: notchViewModel.isDisplayingExpandedLiveActivity
                    )
                )
        }
    }
    
    @MainActor
    @ViewBuilder
    private func renderedContentView(for content: NotchContentProtocol) -> some View {
        Group {
            if notchViewModel.isDisplayingExpandedLiveActivity {
                content.expandedView()
            } else {
                content.compactView()
            }
        }
        .id(content.id)
        .environment(
            \.notchCompactPresentationStyle,
            notchViewModel.isSplitMinimalLeadingActive ? .splitLeading : .compact
        )
        .environment(\.onScrubbingChanged) { [weak notchViewModel] isScrubbing in
            notchViewModel?.isScrubbingContent = isScrubbing
            notchViewModel?.isHoveringScrollableContent = isScrubbing
        }
    }
    
    private var shouldApplyPressScale: Bool {
        notchViewModel.shouldApplyPressScale
    }
    
    private var visibleStrokeColor: Color {
        let strokeOpacity = settingsViewModel.application.notchStrokeOpacity
        let baseColor = notchViewModel.displayedContent?.strokeColor ?? notchViewModel.cachedStrokeColor
        return baseColor.opacity(strokeOpacity)
    }
    
    @ViewBuilder
    private var backdropBlurLayer: some View {
        let isDynamicIsland = notchViewModel.isDynamicIsland
        let isWidthOnly = isBackdropBlurWidthOnly
        let bleedX: CGFloat = 48
        let bleedTop: CGFloat = (isDynamicIsland && !isWidthOnly) ? 28 : 0
        let fadeBottom: CGFloat = isWidthOnly ? 0 : 56
        let totalSize = CGSize(
            width: notchViewModel.presentedNotchSize.width + bleedX * 2,
            height: notchViewModel.presentedNotchSize.height + bleedTop + fadeBottom
        )
        NotchBehindWindowBlurView(
            notchSize: notchViewModel.presentedNotchSize,
            totalSize: totalSize,
            bleedX: bleedX,
            bleedTop: bleedTop,
            fadeBottom: fadeBottom,
            isDynamicIsland: isDynamicIsland,
            dynamicIslandCornerRadius: notchViewModel.dynamicIslandCornerRadius,
            topCornerRadius: notchViewModel.interactiveCornerRadius.top,
            bottomCornerRadius: notchViewModel.interactiveCornerRadius.bottom,
            blurRadius: isWidthOnly ? 3 : 2,
            edgeFeatherRadius: 30,
            isWidthOnly: isWidthOnly
        )
        .frame(width: totalSize.width, height: totalSize.height)
        .offset(y: (fadeBottom - bleedTop) * 0.5)
        .opacity(shouldShowBackdropBlur ? 1 : 0)
        .allowsHitTesting(false)
    }

    private var isBackdropBlurWidthOnly: Bool {
        notchViewModel.notchModel.baseHeight >= notchViewModel.presentedNotchSize.height
    }

    private var shouldShowBackdropBlur: Bool {
        if isBackdropBlurWidthOnly {
            return notchViewModel.notchModel.baseWidth < notchViewModel.presentedNotchSize.width
        }
        return true
    }

    private var shouldShowStroke: Bool {
        guard !suppressesStroke else { return false }
        let isStrokeEnabled = settingsViewModel.application.isShowNotchStrokeEnabled || notchViewModel.displayedContent?.id == NotchContentRegistry.NotchSize.strokeOpacity.id
        return isStrokeEnabled && notchViewModel.shouldRenderStroke
    }
}
