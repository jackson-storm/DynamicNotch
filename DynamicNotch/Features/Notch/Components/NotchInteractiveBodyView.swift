import SwiftUI
internal import AppKit

struct NotchInteractiveBodyView: View {
    @ObservedObject var notchViewModel: NotchViewModel
    @ObservedObject var settingsViewModel: SettingsViewModel
    
    var body: some View {
        NotchSurfaceContainerView(
            notchViewModel: notchViewModel,
            settingsViewModel: settingsViewModel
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
                        strokeColor: minimalStrokeColor(for: secondaryContent)
                    )
                    .offset(x: circleSize + 8)
                    .transition(.scale.combined(with: .opacity).animation(notchViewModel.animations.showLiveActivtyMinimal))
                }
            }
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
    }
    
    private func minimalStrokeColor(for content: NotchContentProtocol) -> Color {
        guard settingsViewModel.application.isShowNotchStrokeEnabled else {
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
    
    private var shouldEnableNotchSwipeGestures: Bool {
        !(
            notchViewModel.isDisplayingExpandedLiveActivity &&
            notchViewModel.displayedContent?.id == NotchContentRegistry.DragAndDrop.trayActive.id
        )
    }
}
