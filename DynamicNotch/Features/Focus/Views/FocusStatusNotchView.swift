//
//  FocusStatusNotchView.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 4/14/26.
//

import SwiftUI
internal import AppKit

struct FocusStatusNotchView: NotchCompactView {
    @Environment(\.isNotchlessScreen) var isNotchlessScreen

    let title: String
    let tint: Color
    let style: FocusAppearanceStyle
    let icon: String

    private var resolvedIcon: String {
        if NSImage(systemSymbolName: icon, accessibilityDescription: nil) != nil {
            return icon
        }
        return "moon.fill"
    }

    var compactLeadingPadding: CGFloat? { isNotchlessScreen ? 5 : 14 }
    var compactTrailingPadding: CGFloat? { isNotchlessScreen ? 7 : 14 }

    var compactLeading: some View {
        Image(systemName: resolvedIcon)
            .font(.system(size: 16, weight: .semibold))
    }

    var compactTrailing: some View {
        if style == .standard {
            Text(verbatim: title)
                .font(.system(size: isNotchlessScreen ? 13 : 14))
                .padding(.bottom, isNotchlessScreen ? 2 : 0)
        }
    }

    var body: some View {
        compactBody
            .foregroundStyle(tint)
    }
}
