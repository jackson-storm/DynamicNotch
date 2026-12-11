//
//  FocusOnNotchContent.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 2/28/26.
//

internal import AppKit
import SwiftUI

struct FocusOnNotchContent: NotchContentProtocol, DynamicIslandCustomizable {
    let id = NotchContentRegistry.Focus.active.id
    let settingsViewModel: SettingsViewModel
    let focusModeType: FocusModeType

    var priority: Int { NotchContentRegistry.Focus.active.priority }
    var isExpandable: Bool { true }
    var supportsMinimalPresentation: Bool { true }
    var appearanceStyle: FocusAppearanceStyle {
        settingsViewModel.connectivity.focusAppearanceStyle
    }
    var strokeColor: Color {
        focusModeType.tint.opacity(0.3)
    }
    
    func compactSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        return .init(width: baseWidth + 70, height: baseHeight)
    }
    
    func dynamicIslandSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        return .init(width: baseWidth + 65, height: baseHeight)
    }

    func expandedSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        return .init(width: baseWidth + 140, height: baseHeight + 60)
    }
    
    func expandedDynamicIslandSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        return .init(width: baseWidth + 200, height: baseHeight + 50)
    }

    func expandedCornerRadius(baseRadius: CGFloat) -> (top: CGFloat, bottom: CGFloat) {
        (top: 24, bottom: 40)
    }

    func expandedDynamicIslandCornerRadius(baseHeight: CGFloat) -> CGFloat {
        baseHeight * 0.5
    }

    @MainActor
    func compactView() -> AnyView {
        AnyView(FocusOnNotchView(style: appearanceStyle, focusModeType: focusModeType))
    }

    @MainActor
    func expandedView() -> AnyView {
        AnyView(FocusOnExpandedNotchView(focusModeType: focusModeType))
    }
}
