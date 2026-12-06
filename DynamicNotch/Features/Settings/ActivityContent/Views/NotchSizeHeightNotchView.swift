//
//  NotchSizeHeightNotchView.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 5/31/26.
//

import SwiftUI

struct NotchSizeHeightNotchView: NotchCompactView {
    @ObservedObject var settingsViewModel: SettingsViewModel
    @Environment(\.isNotchlessScreen) private var isNotchlessScreen

    var compactLeadingPadding: CGFloat? { isNotchlessScreen ? 6 : 16 }
    var compactTrailingPadding: CGFloat? { isNotchlessScreen ? 6 : 16 }

    var compactLeading: some View {
        Image(systemName: "chevron.up.chevron.down")
    }

    var compactTrailing: some View {
        AnimatedLevelText(level: settingsViewModel.notchHeight, fontSize: isNotchlessScreen ? 16 : 18)
    }

    var body: some View {
        compactBody
            .font(.system(size: isNotchlessScreen ? 16 : 18))
            .foregroundColor(.white)
    }
}
