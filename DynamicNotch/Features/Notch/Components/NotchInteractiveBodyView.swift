import SwiftUI
internal import AppKit

struct NotchInteractiveBodyView: View {
    @ObservedObject var notchViewModel: NotchViewModel
    @ObservedObject var settingsViewModel: SettingsViewModel
    
    @State private var minimalBubbleExtraWidth: CGFloat = 0
    @State private var minimalBubbleShiftX: CGFloat = 0
    @State private var minimalBubblePressScale: CGFloat = 1.0
    
    var body: some View {
        NotchSurfaceContainerView(
            notchViewModel: notchViewModel,
            settingsViewModel: settingsViewModel,
            suppressesStroke: isMetaballBridgeActive
        )
        .opacity(isVisiblyHiddenInFullscreen ? 0 : 1)
        .frame(
            width: notchViewModel.presentedNotchSize.width,
            height: notchViewModel.presentedNotchSize.height
        )
        .customNotchPressable(
            notchViewModel: notchViewModel,
            isPressed: $notchViewModel.isPressed,
            baseSize: notchViewModel.presentedNotchSize
        )
        .customNotchMouseSwipeable(
            notchViewModel: notchViewModel,
            isEnabled: shouldEnableNotchSwipeGestures
        )
        .customNotchSwipeDismissable(
            notchViewModel: notchViewModel,
            isEnabled: shouldEnableNotchSwipeGestures
        )
        .background(alignment: .trailing) {
            if notchViewModel.presentedNotchSize.height <= notchViewModel.notchModel.baseHeight {
                if let secondaryContent = notchViewModel.displayedSecondaryLiveActivityContent {
                    let circleSize = notchViewModel.notchModel.baseHeight
                    NotchMinimalBubbleView(
                        notchViewModel: notchViewModel,
                        settingsViewModel: settingsViewModel,
                        content: secondaryContent,
                        baseSize: circleSize,
                        strokeColor: minimalStrokeColor(for: secondaryContent),
                        onMotionChanged: { extraWidth, shiftX, scale in
                            minimalBubbleExtraWidth = extraWidth
                            minimalBubbleShiftX = shiftX
                            minimalBubblePressScale = scale
                        }
                    )
                    .offset(x: circleSize + 8)
                    .transition(
                        .offset(x: -50)
                        .combined(with: .scale)
                        .combined(with: .opacity)
                        .animation(notchViewModel.animations.showLiveActivtyMinimal)
                    )
                }
            }
        }
        .background(alignment: .topLeading) {
            if notchViewModel.presentedNotchSize.height <= notchViewModel.notchModel.baseHeight,
               notchViewModel.displayedSecondaryLiveActivityContent != nil {
                metaballBridgeView(circleSize: notchViewModel.notchModel.baseHeight)
            }
        }
        .background {
            backdropBlurLayer
                .opacity(isVisiblyHiddenInFullscreen ? 0 : 1)
        }
        .offset(
            x: notchViewModel.splitLeadingOffsetX + notchViewModel.horizontalShakeOffset,
            y: notchViewModel.isDynamicIsland ? 9 : 1
        )
        .contextMenu {
            NotchContextMenu(settingsViewModel: settingsViewModel)
        }
        .environment(\.colorScheme, .dark)
        .animation(notchViewModel.animations.strokeVisibility, value: notchViewModel.shouldRenderStroke)
        .animation(notchViewModel.animations.strokeVisibility, value: settingsViewModel.isShowNotchStrokeEnabled)
        .animation(
            isVisiblyHiddenInFullscreen
                ? notchViewModel.animations.hideInFullscreen
                : notchViewModel.animations.showFromFullscreen,
            value: isVisiblyHiddenInFullscreen
        )
        .animation(.easeOut(duration: 0.15), value: isMetaballBridgeActive)
    }
    
    @ViewBuilder
    private func metaballBridgeView(circleSize: CGFloat) -> some View {
        let bleed: CGFloat = 24
        let mainWidth = notchViewModel.presentedNotchSize.width
        let mainHeight = notchViewModel.presentedNotchSize.height
        let mainRect = CGRect(
            x: bleed,
            y: bleed,
            width: mainWidth,
            height: mainHeight
        )
        
        let bubbleW = circleSize + minimalBubbleExtraWidth
        let bubbleH = circleSize
        let bubbleCenterX = bleed + mainWidth + circleSize + 8 + minimalBubbleShiftX - (bubbleW * 0.5)
        let bubbleCenterY = bleed + mainHeight * 0.5
        let bubbleRect = CGRect(
            x: bubbleCenterX - bubbleW * 0.5,
            y: bubbleCenterY - bubbleH * 0.5,
            width: bubbleW,
            height: bubbleH
        )
        let bubbleCorner = min(bubbleW, bubbleH) * 0.5
        
        let gap = bubbleRect.minX - mainRect.maxX
        let mergeRange: CGFloat = 8.0
        let proximity = max(0, min(1, (mergeRange - gap) / mergeRange))
        
        if proximity > 0 {
            let blurRadius = 10.0 * pow(proximity, 0.45)
            let mainPath: Path = notchViewModel.isDynamicIsland
            ? DynamicIslandShape(cornerRadius: notchViewModel.dynamicIslandCornerRadius)
                .path(in: mainRect)
            : NotchShape(
                topCornerRadius: notchViewModel.interactiveCornerRadius.top,
                bottomCornerRadius: notchViewModel.interactiveCornerRadius.bottom
            )
            .path(in: mainRect)
            
            Canvas { context, _ in
                context.addFilter(.alphaThreshold(min: 0.5, color: .black))
                context.addFilter(.blur(radius: blurRadius))
                context.drawLayer { layer in
                    layer.fill(mainPath, with: .color(.black))
                    layer.fill(
                        DynamicIslandShape(cornerRadius: bubbleCorner).path(in: bubbleRect),
                        with: .color(.black)
                    )
                }
            }
            .frame(width: mainWidth + circleSize + 8 + bleed * 2, height: max(mainHeight, circleSize) + bleed * 2)
            .offset(x: -bleed, y: -bleed)
            .allowsHitTesting(false)
        }
    }
    
    private var isMetaballBridgeActive: Bool {
        guard notchViewModel.presentedNotchSize.height <= notchViewModel.notchModel.baseHeight,
              notchViewModel.displayedSecondaryLiveActivityContent != nil else {
            return false
        }
        let gap = 8 + minimalBubbleShiftX - minimalBubbleExtraWidth
        return gap < 8.0
    }
    
    private func minimalStrokeColor(for content: NotchContentProtocol) -> Color {
        guard !isMetaballBridgeActive,
              settingsViewModel.application.isShowNotchStrokeEnabled else {
            return .clear
        }
        return content.strokeColor.opacity(settingsViewModel.application.notchStrokeOpacity)
    }
    
    private var isVisiblyHiddenInFullscreen: Bool {
        guard notchViewModel.isDynamicIsland else { return false }
        guard settingsViewModel.application.isDynamicIslandHiddenInFullscreenEnabled else { return false }
        guard let screen = NSScreen.preferredNotchScreen(for: settingsViewModel) ?? NSScreen.main else { return false }
        return SkyLightOperator.shared.isFullscreenSpaceActive(on: screen) && !notchViewModel.hasDisplayedContent
    }
    
    @ViewBuilder
    private var backdropBlurLayer: some View {
        let isDynamicIsland = notchViewModel.isDynamicIsland
        let isWidthOnly = isBackdropBlurWidthOnly
        let trailingBubbleWidth = backdropTrailingBubbleWidth
        let blurAnchorSize = CGSize(
            width: notchViewModel.presentedNotchSize.width + trailingBubbleWidth,
            height: notchViewModel.presentedNotchSize.height
        )
        let bleedX: CGFloat = isWidthOnly ? 70 : 170
        let bleedTop: CGFloat = isDynamicIsland ? (isWidthOnly ? 9 : 28) : 0
        let fadeBottom: CGFloat = isWidthOnly ? 0 : 72
        let totalSize = CGSize(
            width: blurAnchorSize.width + bleedX * 2,
            height: blurAnchorSize.height + bleedTop + fadeBottom
        )
        NotchBehindWindowBlurView(
            notchSize: blurAnchorSize,
            totalSize: totalSize,
            bleedX: bleedX,
            bleedTop: bleedTop,
            fadeBottom: fadeBottom,
            isDynamicIsland: isDynamicIsland,
            dynamicIslandCornerRadius: notchViewModel.dynamicIslandCornerRadius,
            topCornerRadius: notchViewModel.interactiveCornerRadius.top,
            bottomCornerRadius: notchViewModel.interactiveCornerRadius.bottom,
            blurRadius: isWidthOnly ? 5 : 2,
            edgeFeatherRadius: 60,
            isWidthOnly: isWidthOnly
        )
        .frame(width: totalSize.width, height: totalSize.height)
        .offset(x: trailingBubbleWidth * 0.5, y: (fadeBottom - bleedTop) * 0.5)
        .opacity(shouldShowBackdropBlur ? 1 : 0)
        .allowsHitTesting(false)
    }
    
    private var backdropTrailingBubbleWidth: CGFloat {
        guard notchViewModel.isDynamicIsland,
              isBackdropBlurWidthOnly,
              notchViewModel.displayedSecondaryLiveActivityContent != nil else {
            return 0
        }
        return notchViewModel.notchModel.baseHeight + 8
    }
    
    private var isBackdropBlurWidthOnly: Bool {
        notchViewModel.notchModel.baseHeight + 10 >= notchViewModel.presentedNotchSize.height
    }
    
    private var shouldShowBackdropBlur: Bool {
        if isBackdropBlurWidthOnly {
            return notchViewModel.notchModel.baseWidth + 30 < notchViewModel.presentedNotchSize.width + backdropTrailingBubbleWidth
        }
        return true
    }
    
    private var shouldEnableNotchSwipeGestures: Bool {
        !(
            notchViewModel.isDisplayingExpandedLiveActivity &&
            notchViewModel.displayedContent?.id == NotchContentRegistry.DragAndDrop.trayActive.id
        )
    }
}
