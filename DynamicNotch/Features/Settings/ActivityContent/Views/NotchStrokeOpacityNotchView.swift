//
//  NotchStrokeOpacityNotchView.swift
//  DynamicNotch
//

import SwiftUI

struct NotchStrokeOpacityNotchView: NotchCompactView {
    @ObservedObject var settingsViewModel: SettingsViewModel
    @Environment(\.isNotchlessScreen) private var isNotchlessScreen

    private var opacityPercentage: Int {
        Int(((settingsViewModel.application.notchStrokeOpacity / ApplicationSettingsStore.maxNotchStrokeOpacity) * 100).rounded())
    }

    var compactLeadingPadding: CGFloat? { isNotchlessScreen ? 4 : 14 }
    var compactTrailingPadding: CGFloat? { isNotchlessScreen ? 6 : 14 }

    var compactLeading: some View {
        Image(systemName: "inset.filled.capsule")
            .font(.system(size: isNotchlessScreen ? 16 : 18))
            .foregroundColor(.white)
    }

    var compactTrailing: some View {
        AnimatedLevelText(
            level: opacityPercentage,
            fontSize: isNotchlessScreen ? 13 : 14,
            suffix: "%"
        )
    }
}
